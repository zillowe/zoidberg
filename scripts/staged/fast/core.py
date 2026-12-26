"""What plan.py and simulate.py share: git plumbing, the replay of the staged
commits, reading recipes with `zoi package inspect`, and the job graph.

Nothing here builds, pushes or talks to CI.
"""

import collections
import concurrent.futures
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.parse
from pathlib import Path

import api

HERE = Path(__file__).resolve().parent
PLATFORM = "linux-amd64"
BASE_PACKAGE = "@core/base:dev"  # zoi package build --pure's --root-package


def say(*words):
    print(*words, file=sys.stderr, flush=True)


def git(*args, data=None, env=None, check=True, raw=False):
    p = subprocess.run(
        ["git", *args],
        input=data,
        capture_output=True,
        env={**os.environ, **(env or {})},
    )
    if check and p.returncode:
        sys.exit(f"git {' '.join(args)}: {p.stderr.decode()}")
    if not check:
        return p
    return p.stdout if raw else p.stdout.decode().rstrip("\n")


def tree(ref):
    """{path: (mode, blob)} of a commit."""
    out = {}
    for line in git("ls-tree", "-r", "-z", ref).split("\0"):
        if line:
            meta, path = line.split("\t", 1)
            mode, _, blob = meta.split()
            out[path] = (mode, blob)
    return out


# ── Replaying the staged commits (the rules of push-next.sh) ──


def staged_commits(main, staged):
    base = git("merge-base", staged, main)
    commits = git("rev-list", "--reverse", f"{base}..{staged}").split()
    subjects = [git("log", "-1", "--format=%s", c) for c in commits]
    return base, commits, subjects


def pushed(main, base, subjects):
    """How many staged commits are on main (the last one found by subject)."""
    there = set(git("log", "--format=%s", f"{base}..{main}").split("\n"))
    return max((i + 1 for i, s in enumerate(subjects) if s in there), default=0)


def read_moves(text):
    return [(d, int(n)) for d, n in (l.split() for l in text.splitlines() if l.strip())]


class Replay:
    """Replays staged commits on a tree as push-next.sh does: a path only the
    stage changed is taken, one both sides changed is merged, main winning."""

    def __init__(self, main, moves):
        self.files = tree(main)
        self.moves = moves
        self.notes = []

    def blob(self, sha):
        return git("cat-file", "blob", sha, raw=True)

    def merge(self, base, ours, theirs):
        with tempfile.TemporaryDirectory(prefix="zb-merge-") as d:
            for name, sha in (("m", ours), ("b", base), ("t", theirs)):
                Path(d, name).write_bytes(self.blob(sha))
            p = subprocess.run(
                ["git", "merge-file", "-p", "--ours", f"{d}/m", f"{d}/b", f"{d}/t"],
                capture_output=True,
            )
            if p.returncode > 127:
                sys.exit(f"git merge-file: {p.stderr.decode()}")
        return git("hash-object", "-w", "--stdin", data=p.stdout)

    def apply(self, commit, number, only=None):
        """`only`: a predicate on paths (the trial takes a few recipes)."""
        before, after = tree(f"{commit}^"), tree(commit)
        old = dict(self.files)
        files = self.files
        for path in sorted(before.keys() | after.keys()):
            b, t = before.get(path), after.get(path)
            if b == t or (only and not only(path)):
                continue
            m = old.get(path)
            if m == t:
                continue
            if m == b:
                if t is None:
                    files.pop(path, None)
                else:
                    files[path] = t
            elif b is None or m is None or t is None or m[0] != t[0]:
                self.notes.append(f"{number}: {path}: kept main's")
            else:
                files[path] = (m[0], self.merge(b[1], m[1], t[1]))
                self.notes.append(f"{number}: {path}: merged with main's changes")
        for directory, at in self.moves if only is None else []:
            source = old if number < at else after if number == at else None
            if source is not None:
                inside = directory + "/"
                for path in [p for p in files if p.startswith(inside)]:
                    del files[path]
                files.update({p: v for p, v in source.items() if p.startswith(inside)})
        return files

    def write_tree(self):
        with tempfile.TemporaryDirectory(prefix="zb-index-") as d:
            env = {"GIT_INDEX_FILE": f"{d}/index"}
            data = "".join(f"{m} {b}\t{p}\0" for p, (m, b) in self.files.items())
            git("update-index", "-z", "--index-info", data=data.encode(), env=env)
            return git("write-tree", env=env)


# ── Fixes for staged recipes (--patches DIR) ──


class Patches:
    """Applies every *.patch of a directory to the staged content: each to the
    first stage that touches its package and that it fits. Nothing is fuzzy and
    nothing is left out silently: `finish` exits unless each one is in the
    result (or was on main already)."""

    def __init__(self, directory, head):
        self.pending, self.placed = [], []
        self.why = {}
        files = sorted(p for p in Path(directory).iterdir() if not p.name.startswith((".", "README")))
        odd = [p.name for p in files if p.suffix != ".patch"]
        if odd:
            sys.exit(f"{directory}: not a .patch: {odd}")
        for file in files:
            file = file.resolve()
            listed = git("apply", "--numstat", "-z", str(file), check=False)
            paths = [l.split("\t", 2)[2] for l in listed.stdout.decode().split("\0") if l.count("\t") >= 2]
            if listed.returncode or not paths:
                sys.exit(f"{file}: not a patch git can read: {listed.stderr.decode().strip()}")
            groups = {}
            for path in paths:
                # A package's files can be in directories below its recipe.
                groups.setdefault("/".join(path.split("/")[:-1]), []).append(path)
            tops = [d for d, ps in groups.items() if any(is_recipe(x) for x in ps)]
            for d in list(groups):
                top = max((t for t in tops if d.startswith(t + "/")), key=len, default=None)
                if top:
                    groups[top] += groups.pop(d)
            for d, ps in sorted(groups.items()):
                if not d or d.split("/")[0] not in ("core", "main", "extra", "zillowe"):
                    sys.exit(f"{file.name}: {ps[0]} is not in a package")
                part = {"file": file, "dir": d, "paths": ps, "name": f"{file.name} ({d})"}
                if self.run(tree(head), part, "--reverse") is not None:
                    say(f"  {part['name']}: on main already")
                else:
                    self.pending.append(part)

    def run(self, files, part, *options):
        """The files with the part applied, or None (and self.why)."""
        with tempfile.TemporaryDirectory(prefix="zb-patch-") as d:
            env = {"GIT_INDEX_FILE": f"{d}/index"}
            here = {p: v for p, v in files.items() if p.startswith(part["dir"] + "/")}
            data = "".join(f"{m} {b}\t{p}\0" for p, (m, b) in here.items())
            git("update-index", "-z", "--index-info", data=data.encode(), env=env)
            include = [f"--include={p}" for p in part["paths"]]
            p = git("apply", "--cached", *options, *include, str(part["file"]), env=env, check=False)
            if p.returncode:
                self.why[part["name"]] = p.stderr.decode().strip()
                return None
            out = {}
            for line in git("ls-files", "-s", "-z", env=env).split("\0"):
                if line:
                    meta, path = line.split("\t", 1)
                    out[path] = tuple(meta.split()[:2])
        return {**{p: v for p, v in files.items() if p not in here}, **out}

    def apply(self, replay, before, number):
        """After stage `number` was applied to `before`."""
        for part in list(self.pending):
            inside = part["dir"] + "/"
            keys = {p for p in before.keys() | replay.files.keys() if p.startswith(inside)}
            if all(before.get(p) == replay.files.get(p) for p in keys):
                continue
            result = self.run(replay.files, part)
            if result is None:
                continue
            replay.files.clear()
            replay.files.update(result)
            self.pending.remove(part)
            self.placed.append(part)
            say(f"  {part['name']}: in staged commit {number}")

    def finish(self, files, only=None):
        bad = []
        for part in self.pending:
            if only and not only(part["dir"] + "/"):
                continue
            why = self.why.get(part["name"], "")
            bad.append(f"{part['name']}: fits no stage that is left. {why}")
        for part in self.placed:
            if self.run(files, part, "--reverse") is None:
                bad.append(f"{part['name']}: a later stage undid it. {self.why.get(part['name'], '')}")
        if bad:
            sys.exit("PATCHES NOT APPLIED:\n  " + "\n  ".join(bad))


# ── Recipes ──


def is_recipe(path):
    return path.endswith(".pkg.lua") and not path.startswith(".")


class Recipes:
    """`zoi package inspect --json` of recipes at given trees, cached by content.

    zoi runs offline, as the calling user, with a throw-away HOME.
    """

    def __init__(self, cache):
        if os.getuid() == 0:
            sys.exit("not as root: recipes are evaluated by zoi")
        self.cache = Path(cache)
        self.cache.mkdir(parents=True, exist_ok=True)
        self.dir = Path(tempfile.mkdtemp(prefix="zb-inspect-", dir=os.environ.get("TMPDIR")))
        (self.dir / "home").mkdir()
        self.at = {}
        self.zoi = shutil.which("zoi") or sys.exit("zoi is not installed")
        self.seen = {}

    def close(self):
        shutil.rmtree(self.dir, ignore_errors=True)

    def checkout(self, files):
        """Makes the scratch tree hold what recipes read: themselves, the files
        next to them and lua-utils."""
        want = {p: v for p, v in files.items() if p.split("/")[0] not in ("index", ".gitlab")}
        root = self.dir / "tree"
        for p in self.at.keys() - want.keys():
            (root / p).unlink(missing_ok=True)
        new = [p for p, v in want.items() if self.at.get(p) != v]
        if new:
            with tempfile.TemporaryDirectory(prefix="zb-index-") as d:
                env = {"GIT_INDEX_FILE": f"{d}/index"}
                data = "".join(f"{want[p][0]} {want[p][1]}\t{p}\0" for p in new)
                git("update-index", "-z", "--index-info", data=data.encode(), env=env)
                git("checkout-index", "-a", "-f", f"--prefix={root}/", env=env)
        self.at = want

    def inspect(self, path):
        env = {
            "PATH": "/usr/bin:/bin",
            "HOME": str(self.dir / "home"),
            "LANG": "C.UTF-8",
        }
        p = subprocess.run(
            [self.zoi, "package", "inspect", path, "--json", "--offline", "--platform", PLATFORM],
            capture_output=True,
            cwd=self.dir / "tree",
            env=env,
            timeout=60,
        )
        try:
            return json.loads(p.stdout)
        except ValueError:
            return {"error": (p.stderr or p.stdout).decode()[-400:]}

    def load(self, files, paths):
        """{path: package} for `paths` in the tree `files`."""
        shared = sorted((p, v[1]) for p, v in files.items() if p.startswith("lua-utils/"))
        salt = hashlib.sha256(repr(shared).encode()).hexdigest()[:16]
        out, todo = {}, []
        for p in paths:
            key = hashlib.sha256(f"2 {salt} {p} {files[p][1]}".encode()).hexdigest()
            if key in self.seen:
                out[p] = self.seen[key]
                continue
            f = self.cache / key[:2] / f"{key}.json"
            if f.exists():
                out[p] = self.seen[key] = json.loads(f.read_text())
            else:
                todo.append((p, key, f))
        if todo:
            self.checkout(files)
            with concurrent.futures.ThreadPoolExecutor(8) as pool:
                for (p, key, f), pkg in zip(todo, pool.map(lambda t: self.inspect(t[0]), todo)):
                    out[p] = self.seen[key] = pkg
                    if "error" not in pkg:
                        f.parent.mkdir(exist_ok=True)
                        f.write_text(json.dumps(pkg))
        return out


# ── Index lines every job can use ──

PACKAGES = "packages/generic"


def archive_keys(pkg):
    return pkg.get("sub_packages") or [""]


def blobs(shas):
    """{sha: content}, read in one go."""
    shas = sorted(shas)
    data = git("cat-file", "--batch", data=("\n".join(shas) + "\n").encode(), raw=True)
    out, at = {}, 0
    for sha in shas:
        end = data.index(b"\n", at)
        size = int(data[at:end].split()[2])
        out[sha] = data[end + 1 : end + 1 + size]
        at = end + size + 2
    return out


def published_text(pkg, key, suffix):
    """What is published as the archive's .hash, .size or .deps; None only when
    the server says there is none (under neither name, as Zoi tries them)."""
    plain = str(pkg["version"])
    for version in dict.fromkeys((full_version(pkg), plain)):
        name = f"{pkg['name']}-{version}-{PLATFORM}{'.' + key if key else ''}.zpa.{suffix}"
        url = "/".join([PACKAGES, *(urllib.parse.quote(x) for x in (package_id(pkg), version, name))])
        status, _, body = api.ask(url)
        if status == 200:
            return body.decode()
        if status != 404:
            sys.exit(f"{url}: HTTP {status}")
    return None


def look_up_cached(pkg, key, known, cache):
    """`look_up`, with .size and .deps from `cache` when the .hash, which is
    always asked for, is the one they were read with. What the base's index
    has (`known`) was published before the plan: what it lacks, most often
    .deps, is asked for once a day."""
    f = Path(cache, f"{package_id(pkg)}-{full_version(pkg)}-{key}.json")
    try:
        old = json.loads(f.read_text())
    except (OSError, ValueError):
        old = None
    if known:
        if old and old.get("known") == known and time.time() - f.stat().st_mtime < 86400:
            return old["found"]
        found = look_up(pkg, key, known)
        part = f.with_suffix(f".{os.getpid()}")
        part.write_text(json.dumps({"known": known, "found": found}))
        part.replace(f)
        return found
    if old and all(old.get(k) for k in ("hash", "size", "deps")):
        now = look_up(pkg, key, {k: v for k, v in old.items() if k not in ("hash", "name")})
        if now.get("hash") == old["hash"]:
            return now
    info = look_up(pkg, key, known)
    if info and all(info.get(k) for k in ("hash", "size", "deps")):
        part = f.with_suffix(f".{os.getpid()}")
        part.write_text(json.dumps(info))
        part.replace(f)
    return info


def look_up(pkg, key, known):
    """The archive's part of an index line (as crates/sync does it), keeping
    what `known` has. Every field left out is one the server does not have."""
    info = dict(known or {})
    if not info.get("hash"):
        text = published_text(pkg, key, "hash")
        words = (text or "").split()
        digest = next((w.lower() for w in words if re.fullmatch(r"[0-9a-fA-F]{128}|[0-9a-fA-F]{64}", w)), None)
        if digest:
            info["hash"] = digest
            if len(words) > 1 and words[1].lstrip("*").endswith(".zpa"):
                info["name"] = words[1].lstrip("*")
    if not info.get("size"):
        text = published_text(pkg, key, "size")
        size = dict(re.findall(r"^(down|install):\s*(\d+)\s*$", text or "", re.M))
        if size:
            info["size"] = [int(size.get("down", 0)), int(size.get("install", 0))]
    if not info.get("deps"):
        text = published_text(pkg, key, "deps")
        if text:
            info["deps"] = json.loads(text)
    if not info:
        return None
    info.setdefault("name", f"{pkg['name']}-{full_version(pkg)}-{PLATFORM}{'.' + key if key else ''}.zpa")
    return info


def index_lines(files, head, cache):
    """The index lines to put in place of head's, for the recipes in `files`.

    `zoi sync` looks up what the index lacks, in every job: recipes without a
    line for their content, and archives without an entry (a lookup that failed
    when the index was made). It does not notice an entry that lacks only a
    field for the same reason. So everything missing is asked for here, once;
    what is not published stays null, which Zoi does not look up."""
    lines = {}
    for text in git("show", f"{head}:index/{PLATFORM}.jsonl").splitlines()[1:]:
        line = json.loads(text)
        lines[line["path"]] = line
    recipes = [p for p in files if is_recipe(p)]
    contents = blobs({files[p][1] for p in recipes})
    digest = {p: "sha512-" + hashlib.sha512(contents[files[p][1]]).hexdigest() for p in recipes}
    fresh = [p for p in recipes if p not in lines or lines[p]["recipe"] != digest[p]]
    lines = {p: lines[p] for p in recipes if p not in fresh}
    made = evaluate(files, fresh, cache)
    lines.update(made)
    # What is not in the list of all published versions has no files to ask for.
    versions, unpublished = api.published(), set()
    todo = []
    for path, line in lines.items():
        if line["package"].get("zpa") is False:
            continue
        pkg = line["package"]
        there = {full_version(pkg), str(pkg["version"])} & set(versions.get(package_id(pkg), ()))
        for key in archive_keys(pkg):
            have = line["archives"].get(key)
            if not there and not have:
                if key not in line["archives"] or have is not None:
                    line["archives"][key] = None
                    unpublished.add(path)
            elif not have or not all(have.get(f) for f in ("hash", "size", "deps")):
                todo.append((path, key, have))
    say(f"index/: {len(fresh)} recipe(s) without a line, asking for what {len(todo)} archive(s) lack")
    changed = set(made) | unpublished
    archives = Path(cache).parent / "fast-archives"
    archives.mkdir(parents=True, exist_ok=True)
    with concurrent.futures.ThreadPoolExecutor(16) as pool:
        found = pool.map(lambda t: look_up_cached(lines[t[0]]["package"], t[1], t[2], archives), todo)
        for (path, key, have), info in zip(todo, found):
            if key in lines[path]["archives"] and info == have:
                continue
            lines[path]["archives"][key] = info
            changed.add(path)
    say(f"index/: {len(changed)} line(s) completed")
    for path in changed:
        for key, info in lines[path]["archives"].items():
            if info and not (info.get("hash") and info.get("size")):
                say(f"  {path} {key}: published without its .hash or .size")
    return [lines[p] for p in sorted(changed)]


def evaluate(files, paths, cache):
    """`evaluate_now`, cached by all it reads: Zoi, repo.yaml, lua-utils, the
    recipe and the files next to it."""
    if not paths:
        return {}
    zoi = subprocess.run(["zoi", "--version"], capture_output=True, text=True).stdout
    beside = collections.defaultdict(list)
    for p, v in sorted(files.items()):
        if p == "repo.yaml" or p.startswith("lua-utils/"):
            beside[""].append((p, v))
        elif not is_recipe(p):
            beside[str(Path(p).parent)].append((p, v))
    out, at = {}, {}
    for p in paths:
        read = [zoi, PLATFORM, beside[""], p, files[p], beside[str(Path(p).parent)]]
        at[p] = Path(cache, hashlib.sha256(repr(read).encode()).hexdigest() + ".json")
        try:
            out[p] = json.loads(at[p].read_text())
        except (OSError, ValueError):
            pass
    made = evaluate_now(files, [p for p in paths if p not in out]) if len(out) < len(paths) else {}
    Path(cache).mkdir(parents=True, exist_ok=True)
    for p, line in made.items():
        part = at[p].with_suffix(f".{os.getpid()}")
        part.write_text(json.dumps(line))
        part.replace(at[p])
    out.update(made)
    return out


def evaluate_now(files, paths):
    """{path: line} of recipes, as Zoi writes them, without their archives."""
    zoi = shutil.which("zoi") or sys.exit("zoi is not installed")
    if os.getuid() == 0:
        sys.exit("not as root: recipes are evaluated by zoi")
    with tempfile.TemporaryDirectory(prefix="zb-lines-") as d:
        root = Path(d, "tree")
        dirs = {str(Path(p).parent) + "/" for p in paths}
        want = {
            p: v
            for p, v in files.items()
            if p == "repo.yaml"
            or p.startswith("lua-utils/")
            or p in paths
            or (not is_recipe(p) and str(Path(p).parent) + "/" in dirs)
        }
        env = {"GIT_INDEX_FILE": f"{d}/index"}
        data = "".join(f"{m} {b}\t{p}\0" for p, (m, b) in want.items())
        git("update-index", "-z", "--index-info", data=data.encode(), env=env)
        git("checkout-index", "-a", "-f", f"--prefix={root}/", env=env)
        p = subprocess.run(
            [zoi, "reg", "gen-meta", "--index", PLATFORM],
            cwd=root,
            env={"PATH": "/usr/bin:/bin", "HOME": d, "LANG": "C.UTF-8"},
            capture_output=True,
            text=True,
        )
        if p.returncode:
            sys.exit(f"zoi reg gen-meta: {p.stderr[-500:]}{p.stdout[-500:]}")
        made = [json.loads(t) for t in Path(root, "index", f"{PLATFORM}.jsonl").read_text().splitlines()[1:]]
    return {line["path"]: {**line, "archives": {}} for line in made}


def full_version(pkg, version=None):
    epoch = pkg.get("epoch") or 0
    version = version or pkg.get("version") or default_channel(pkg)
    return (f"{epoch}_" if epoch > 0 else "") + f"{version}-{pkg.get('revision') or '1'}"


def default_channel(pkg):
    versions = pkg.get("versions") or {}
    return versions.get("stable") or next(iter(versions.values()), None)


def package_id(pkg):
    """The name the package's archives are uploaded under."""
    return ".".join(filter(None, [(pkg.get("repo") or "").replace("/", "."), pkg["name"]]))


def ref_of(pkg):
    return f"{pkg['repo']}/{pkg['name']}"


def job_name(pkg):
    return f"build-{PLATFORM}-{pkg['repo']}-{pkg['name']}".replace("/", "-")


DEP = re.compile(r"^(?:zoi:)?(?:#[^@]*)?@(?P<ref>[^:@<>=~^ ]+)(?::(?P<sub>[^@<>=~^ ]+))?")


def parse_dep(text):
    """('core/zlib', 'dev' or None) of a dependency string; None if not Zoi's."""
    m = DEP.match(text.strip())
    return (m["ref"], m["sub"]) if m else None


def group_deps(group, sub=None, unknown=None):
    """Every dependency a group can bring in: the required ones, every choice
    of its options and what it recommends. More than an install takes, never
    less; optional ones are never installed by a build."""
    if not group:
        return []
    if isinstance(group, list):
        return group
    out = list(group.get("required") or [])
    for option in group.get("options") or []:
        out += option.get("depends") or []
    out += group.get("recommends") or []
    if sub:
        out += group_deps((group.get("sub_packages") or {}).get(sub))
    return out


def flatten(deps):
    """Dependency strings may hold alternatives: `a or b`, `a if b`."""
    for text in deps:
        for part in re.split(r"\s+(?:or|and|if|unless|else|with)\s+|[()|]", text):
            if part.strip():
                yield part.strip()


def runtime_deps(pkg, sub):
    group = (pkg.get("dependencies") or {}).get("runtime")
    subs = [sub] if sub else (pkg.get("main_subs") or (["main"] if pkg.get("sub_packages") else [None]))
    out = set()
    for s in subs:
        out.update(d for d in map(parse_dep, flatten(group_deps(group, s))) if d)
    return out


def build_deps(pkg):
    """What a `--pure --test` build installs: every build type's build
    dependencies and the test dependencies of every sub-package."""
    deps = pkg.get("dependencies") or {}
    out = []
    build = deps.get("build")
    if isinstance(build, dict) and "types" in build:
        groups = list(build["types"].values())
    elif isinstance(build, list) and build and isinstance(build[0], dict):
        groups = [b.get("packages") for b in build]
    else:
        groups = [build]
    groups.append(deps.get("test"))
    for g in groups:
        out += group_deps(g)
        if isinstance(g, dict):
            for s in g.get("sub_packages") or {}:
                out += group_deps(g["sub_packages"][s])
    return {d for d in map(parse_dep, flatten(out)) if d}


class View:
    """The recipes of one tree by name, to follow dependencies in."""

    def __init__(self, packages):
        self.path = {}
        self.pkg = {}
        for path, pkg in packages.items():
            if "error" not in pkg:
                self.path[ref_of(pkg)] = path
                self.pkg[ref_of(pkg)] = pkg
        self.memo = {}

    def deps(self, node):
        if node not in self.memo:
            pkg = self.pkg.get(node[0])
            self.memo[node] = runtime_deps(pkg, node[1]) if pkg else set()
        return self.memo[node]

    def closure(self, roots):
        """Every (package, sub-package) an install of `roots` can bring in."""
        seen, todo = set(roots), list(roots)
        while todo:
            for d in self.deps(todo.pop()):
                if d not in seen:
                    seen.add(d)
                    todo.append(d)
        return seen


# ── The job graph ──


def ancestors(needs):
    """Bitset of all (transitive) needs per job; jobs only need earlier ones."""
    anc = []
    for n in needs:
        bits = 0
        for d in n:
            bits |= 1 << d | anc[d]
        anc.append(bits)
    return anc


def reduce_needs(needs):
    """Transitive reduction: leaves out needs another need already implies."""
    anc = ancestors(needs)
    out = []
    for n in needs:
        implied = 0
        for d in n:
            implied |= anc[d]
        out.append(sorted(d for d in n if not implied >> d & 1))
    return out, anc


def bits(value):
    i = 0
    while value:
        if value & 1:
            yield i
        value >>= 1
        i += 1
