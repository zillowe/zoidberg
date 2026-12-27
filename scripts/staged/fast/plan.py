#!/usr/bin/env python3
"""Plans the rest of the staged rebuild as one pipeline whose build jobs wait
for exactly the builds they need (`needs`), instead of one pipeline per stage.

    plan.py build  --staged REF [--skip N,N] [--patches DIR] [--only REPO/NAME,...]
    plan.py repair [--again]
    plan.py report

`build` replays the staged commits that are not on main yet on HEAD (main plus
the CI commits), one commit each as push-next.sh would, plans their builds and
adds a last commit with the plan: plan.tsv (what each job sees, for job.sh),
child.yml (the jobs, for generate-child) and state.json (for `repair`).
`--only` takes a few recipes instead: the trial.

`repair` runs on a newer main that has fixes for failed recipes. It plans those
and what they blocked, and leaves alone what is published or what a running
pipeline still builds. It is also how a stopped run goes on. It finds the
pipelines of the plan's earlier pushes by itself.

Both only write commits to HEAD of this work tree. Nothing is pushed.
"""

import argparse
import collections
import concurrent.futures
import json
import os
import statistics
import sys
import urllib.parse
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))  # also with python3 -I

import api
from core import (
    BASE_PACKAGE,
    HERE,
    PLATFORM,
    Patches,
    Recipes,
    Replay,
    View,
    ancestors,
    bits,
    build_deps,
    full_version,
    git,
    index_lines,
    is_recipe,
    job_name,
    package_id,
    parse_dep,
    pushed,
    read_moves,
    reduce_needs,
    ref_of,
    say,
    staged_commits,
    tree,
)

REL = "scripts/staged/fast"
MAX_NEEDS = 50  # GitLab.com, docs: ci/yaml `needs`
MAX_JOBS = 2000  # GitLab.com Ultimate, docs: user/gitlab_com
RUNNER_LIMIT = 180  # minutes; hosted runners stop every job after 3 hours
SIZES = ("small", "medium", "large", "xlarge", "2xlarge")
SHARE = 0.5  # compute minutes per job minute (GitLab for Open Source, public)


# ── How long a build takes, on which runner ──


def kind_of(pkg):
    """What decides a build's length when it was never measured."""
    refs = {d[0] for d in build_deps(pkg)}
    has = lambda *names: any(n in refs for n in names)
    path = ref_of(pkg)
    if has("core/rust", "zillowe/rust"):
        return "rust"
    if has("main/ghc", "core/go", "main/jdk-openjdk", "core/nodejs"):
        return "other"
    if has("main/kde/extra-cmake-modules") or path.startswith("main/kde/"):
        return "kde"
    if any("qt6" in r or "qt5" in r for r in refs):
        return "qt"
    if has("core/cmake"):
        return "cmake"
    if "/python/" in path or "/perl/" in path or "/ruby/" in path:
        return "script"
    if has("core/meson"):
        return "meson"
    return "make"


# Minutes on a small runner for a build nobody measured: the mean of the
# registry's measured builds of its kind. Of kde and qt there are none yet, so
# those two are guesses.
GUESS = {"rust": 11, "other": 7, "kde": 11, "qt": 14, "cmake": 7, "script": 3.7, "meson": 4.6, "make": 5}
SETUP = 3.0  # of these, what more cores do not shorten (image, clone, sysroot)
# Known to take long; minutes on the runner their recipe (or HEAVY) names.
HEAVY = {
    "main/gnome/webkitgtk": (150, "2xlarge"),
    "main/cef": (150, "2xlarge"),
    "main/firefox": (90, "2xlarge"),
    "main/zen-browser": (90, "2xlarge"),
    "main/libreoffice": (150, "2xlarge"),
    "main/ghc": (60, "2xlarge"),
    "main/gnome/gtk4": (10, "large"),
    "main/gst-plugins-base": (7, "large"),
    "main/gst-plugins-bad": (10, "large"),
    "main/kde/qt6-webengine": (120, "2xlarge"),
    "main/samba": (15, "large"),
    "main/jdk-openjdk": (45, "2xlarge"),
    "main/kde/krita": (45, "2xlarge"),
    "main/kde/digikam": (40, "2xlarge"),
    "main/kde/kdenlive": (25, "2xlarge"),
    "extra/fluxer": (60, "2xlarge"),
    "extra/t3code": (40, "2xlarge"),
    "extra/virtualbox": (45, "2xlarge"),
    "extra/cuda": (21, "2xlarge"),
}
CORES = {"small": 2, "medium": 4, "large": 8, "xlarge": 16, "2xlarge": 32}


def faster(minutes, size, serial):
    """Estimated minutes of a small runner's build on a larger one."""
    work = max(0.0, minutes - SETUP - serial)
    return SETUP + serial + work * 2 / CORES[size]


class Durations:
    def __init__(self, path):
        self.measured = {}
        data = json.loads(Path(path).read_text()) if Path(path).exists() else {}
        for name, runs in data.items():
            self.measured[name] = [(m, s) for m, s in runs]

    def small(self, pkg):
        """(minutes, measured?, size they are for)."""
        runs = self.measured.get(job_name(pkg))
        if runs:
            size = runs[-1][1]
            return statistics.median([m for m, s in runs if s == size]), True, size
        if ref_of(pkg) in HEAVY:
            minutes, size = HEAVY[ref_of(pkg)]
            return minutes, False, size
        tag = tag_size(pkg)
        if tag != "small":
            # Whoever wrote the recipe expected a long build.
            return 25.0, False, tag
        return float(GUESS[kind_of(pkg)]), False, "small"


def tag_size(pkg):
    tags = (pkg.get("ci") or {}).get("tags") or {}
    tag = tags.get(PLATFORM) or tags.get("linux") or "saas-linux-small-amd64"
    return tag.removeprefix("saas-linux-").removesuffix("-amd64")


def choose_runners(jobs, needs, durations):
    """Runner size, expected minutes and timeout of every job.

    A recipe's own ci.tags stay. Besides: slow compiles get more cores, and so
    does what is on or near the longest chain, while that shortens it."""
    for j in jobs:
        minutes, measured, size = durations.small(j["pkg"])
        j["measured"], j["size"], j["minutes"] = measured, size, minutes
        j["kind"] = kind_of(j["pkg"])
        own = tag_size(j["pkg"])
        if SIZES.index(own) > SIZES.index(size):
            j["size"] = own
            j["minutes"] = faster(minutes, own, 0.5)
        elif size == "small" and j["kind"] in ("rust", "kde", "qt", "cmake") and minutes >= 10:
            j["size"] = "large"
            j["minutes"] = faster(minutes, "large", 1.0)
    for _ in range(400):
        chain, _ = critical(jobs, needs)
        grown = False
        for i in chain:
            j = jobs[i]
            if j["size"] in ("small", "medium") and j["kind"] != "script" and j["minutes"] >= SETUP + 2:
                before = j["minutes"]
                j["minutes"] = faster(before, "large", 1.0)
                j["size"] = "large"
                grown = grown or j["minutes"] < before - 0.5
        if not grown:
            break
    for j in jobs:
        # What the trial's six jobs took beyond the estimates, without the
        # lookups index.jsonl has since made unnecessary.
        j["minutes"] += 0.9
        # Generous: a wrong guess must not kill a good build, a hang must not
        # use up three hours.
        room = 2.5 if j["measured"] else 4
        floor = 25 if j["measured"] else 90
        if not j["measured"] and (j["size"] in ("xlarge", "2xlarge") or j["minutes"] >= 25):
            floor = RUNNER_LIMIT
        j["timeout"] = int(min(RUNNER_LIMIT, max(floor, -(-j["minutes"] * room // 5) * 5)))


def critical(jobs, needs):
    """(the longest chain, when each job can finish) without failures."""
    end, via = [], []
    for i, n in enumerate(needs):
        last = max(n, key=lambda d: end[d], default=None)
        end.append((end[last] if last is not None else 0) + jobs[i]["minutes"])
        via.append(last)
    chain, i = [], max(range(len(end)), key=end.__getitem__, default=None)
    while i is not None:
        chain.append(i)
        i = via[i]
    return chain[::-1], end


# ── The plan ──


def is_published(published, pkg, version=None):
    have = published.get(package_id(pkg), ())
    # Builds from before archives carried their revision still count (Zoi falls
    # back to the plain version), unless a later one of that version has it.
    plain = version or pkg.get("version")
    revised = any(h.rpartition("-")[0].endswith(str(plain)) and h != plain for h in have)
    return full_version(pkg, version) in have or (plain in have and not revised)


def plan_jobs(stages, first, first_files, published):
    """The build jobs of `stages`, with the indexes of the jobs each needs.

    A job of stage N sees the registry as it was before stage N, which is the
    order the staged branch was made and checked for. So it needs the builds of
    earlier stages among all it can install, and none of its own stage."""
    jobs, needs, latest = [], [], {}
    unpublished = collections.defaultdict(set)
    absent = collections.defaultdict(set)
    before, before_files = first, first_files
    was = {ref_of(p): path for path, p in first.items() if "error" not in p}
    root = parse_dep(BASE_PACKAGE)
    for stage in stages:
        view = View(before)
        fresh = []
        for path in stage["recipes"]:
            pkg = stage["packages"][path]
            if "error" in pkg:
                sys.exit(f"stage {stage['number']}: {path}: {pkg['error']}")
            if pkg.get("zpa") is False:
                continue
            old = before.get(path)
            same = old and all(old.get(k) == pkg.get(k) for k in ("epoch", "version", "versions", "revision"))
            if same and not stage["rebuild"]:
                continue
            if pkg.get("versions"):
                sys.exit(f"{path}: recipes with channels are not planned; leave it to a normal push")
            if pkg.get("platforms") != [PLATFORM]:
                sys.exit(f"{path}: for {pkg.get('platforms')}, only {PLATFORM} is planned; leave it to a normal push")
            need = set()
            for ref in {node[0] for node in view.closure(build_deps(pkg) | {root})}:
                source = view.path.get(ref)
                if source is None:
                    absent[ref].add(path)
                elif ref in latest:
                    need.add(latest[ref])
                else:
                    dep = view.pkg[ref]
                    if dep.get("zpa") is not False and not is_published(published, dep):
                        unpublished[ref].add(path)
            number = len(jobs)
            jobs.append(
                {
                    "n": number,
                    "name": job_name(pkg),
                    "recipe": path,
                    "stage": stage["number"],
                    "commit": stage["commit"],
                    "ref": ref_of(pkg),
                    "version": pkg["version"],
                    "full": full_version(pkg),
                    "was": was.get(ref_of(pkg), "-"),
                    "pkg": pkg,
                }
            )
            needs.append(need)
            fresh.append((ref_of(pkg), number))
        for ref, number in fresh:
            if ref in latest:
                sys.exit(f"{ref} is built twice (stages {jobs[latest[ref]]['stage']} and {stage['number']}): skip one")
            latest[ref] = number
        before, before_files = stage["packages"], stage["files"]
    names = collections.Counter(j["name"] for j in jobs)
    if any(c > 1 for c in names.values()):
        sys.exit(f"job names used twice: {[n for n, c in names.items() if c > 1]}")
    return jobs, needs, unpublished, absent


def gate_needs(needs):
    """Splits needs over GitLab's limit over gate jobs: (needs, gates)."""
    out, gates = [], []
    for n in needs:
        n = [("job", d) for d in n]
        while len(n) > MAX_NEEDS:
            gates.append(n[:MAX_NEEDS])
            n = n[MAX_NEEDS:] + [("gate", len(gates) - 1)]
        out.append(n)
    return out, gates


def marker(j):
    """What job.sh uploads once all files of a build are published."""
    return f"{package_id(j['pkg'])}/{j['full']}/{j['pkg']['name']}-{j['full']}-{PLATFORM}.complete"


def render_tsv(base, jobs, anc, fixes):
    lines = [f"base\t{base}"]
    for j, a in zip(jobs, anc):
        row = "".join("1" if a >> m & 1 else "0" for m in range(j["n"])) or "-"
        lines.append("\t".join(["job", str(j["n"]), j["name"], j["recipe"], j["commit"], row, j["was"], marker(j)]))
    lines += [f"fix\t{n}\t{path}" for n, path in fixes]
    return "\n".join(lines) + "\n"


PLANNED = """\
# Made by scripts/staged/fast/plan.py; appended to generate-child's header and
# .linux-build.
.planned-build:
  extends: .linux-build
  timeout: 1h
  # Only after download errors (75, see job.sh; the job itself tried again
  # before) or a runner that broke: a failed compile or test fails again.
  retry:
    max: 2
    exit_codes: [75]
    when: [runner_system_failure, runner_interrupted, scheduler_failure, api_failure]
  variables:
    ZOI_BUILD_PLATFORM: linux-amd64
    PKG_VERSION_OVERRIDE: ""
"""

# Shows what no build of the trial can: it fails (75, retried once) until the
# pipeline is 6 minutes old, so its dependent is skipped; retried by hand after
# that it passes, and its dependent has to start by itself.
TRIAL = """
.trial-check:
  stage: build
  image: alpine:latest
  tags: [saas-linux-small-amd64]
  timeout: 5m
  variables:
    GIT_STRATEGY: none

trial-fails-first:
  extends: .trial-check
  needs: []
  retry:
    max: 1
    exit_codes: [75]
  script:
    - AGE=$(($(date +%s) - $(date -d "$(echo "$CI_PIPELINE_CREATED_AT" | tr T ' ' | tr -d Z)" +%s)))
    - echo "The pipeline is $AGE s old"; [ "$AGE" -gt 360 ] || exit 75

trial-blocked:
  extends: .trial-check
  needs: [{job: trial-fails-first, artifacts: false}]
  script: echo "Started once trial-fails-first had passed"
"""


def render_yaml(jobs, needs, build, trial=False):
    """child.yml for the jobs in `build` (indexes); needs on others are left
    out, as those are published."""
    kept, _ = reduce_needs_among(needs, build)
    split, gates = gate_needs([kept[i] for i in build])
    out = [PLANNED]

    def need_lines(items):
        if not items:
            return ["  needs: []"]
        names = [jobs[d]["name"] if k == "job" else f"gate-{d}" for k, d in items]
        return ["  needs:", *(f"    - {{job: {n}, artifacts: false}}" for n in names)]

    for g, items in enumerate(gates):
        out.append(
            "\n".join(
                [f"gate-{g}:", "  stage: build", "  tags: [saas-linux-small-amd64]", "  image: alpine:latest"]
                + ["  timeout: 5m", "  variables: {GIT_STRATEGY: none}", "  script: 'true'"]
                + need_lines(items)
            )
            + "\n"
        )
    for i, items in zip(build, split):
        j = jobs[i]
        out.append(
            "\n".join(
                [
                    f"{j['name']}:",
                    "  extends: .planned-build",
                    f"  tags: [saas-linux-{j['size']}-amd64]",
                    f"  timeout: {j['timeout']}m",
                    *need_lines(items),
                    "  variables:",
                    f"    PLAN_JOB: \"{j['n']}\"",
                    f"    PKG_FILE: \"{j['recipe']}\"",
                    f"    PKG_VERSION: \"{j['version']}\"",
                ]
            )
            + "\n"
        )
    text = "\n".join(out)
    return text + TRIAL if trial else text


def reduce_needs_among(needs, build):
    """Needs between the jobs of `build` only, following those left out."""
    inside = set(build)
    anc = ancestors(needs)
    only = [{d for d in bits(anc[i]) if d in inside} if i in inside else set() for i in range(len(needs))]
    return reduce_needs(only)


def write_plan(base, jobs, needs, build, fixes, info, message, cache, trial=False):
    anc = ancestors(needs)
    # What planned jobs see outside the plan: base, and repairs from HEAD.
    seen = tree(base)
    now = tree("HEAD")
    for path in (path for n, path in fixes if n == "*"):
        if path in now:
            seen[path] = now[path]
        else:
            seen.pop(path, None)
    lines = index_lines(seen, base, Path(cache).parent / "fast-lines")
    here = Path(git("rev-parse", "--show-toplevel"), REL)
    here.mkdir(parents=True, exist_ok=True)
    child = render_yaml(jobs, needs, build, trial)
    (here / "plan.tsv").write_text(render_tsv(base, jobs, anc, fixes))
    (here / "child.yml").write_text(child)
    (here / "index.jsonl").write_text("".join(json.dumps(l, separators=(",", ":")) + "\n" for l in lines))
    keep = ("n", "name", "recipe", "stage", "commit", "ref", "version", "full", "was")
    keep += ("size", "minutes", "measured", "timeout", "kind")
    state = {
        **info,
        "base": base,
        "build": build,
        "needs": [sorted(n) for n in needs],
        "jobs": [{k: j[k] for k in keep} for j in jobs],
    }
    state["fixes"] = [list(f) for f in fixes]
    (here / "state.json").write_text(json.dumps(state, indent=0, sort_keys=True) + "\n")
    if len(build) > MAX_JOBS - 50:
        sys.exit(f"{len(build)} jobs: more than a pipeline takes")
    git("add", "-A", REL)
    git("commit", "-q", *([] if os.environ.get("NOSIGN") else ["-S"]), "-m", message)
    say(f"child.yml: {len(build)} build jobs, {len(child) // 1024} KiB")
    return git("rev-parse", "HEAD")


def commit_tree(files_tree, parent, like=None, message=None):
    env = {}
    if like:
        name, mail, date = git("log", "-1", "--date=raw", "--format=%an%n%ae%n%ad", like).split("\n")
        env = {"GIT_AUTHOR_NAME": name, "GIT_AUTHOR_EMAIL": mail, "GIT_AUTHOR_DATE": date}
    message = message or git("log", "-1", "--format=%B", like)
    sign = "--no-gpg-sign" if os.environ.get("NOSIGN") else "-S"
    return git("commit-tree", sign, "-p", parent, "-F", "-", files_tree, data=message.encode(), env=env)


def clean_or_exit():
    if git("status", "--porcelain", "--untracked-files=no"):
        sys.exit("the work tree has changes: commit them first")


def refuse_replacing(there, allowed):
    """Stops when builds would upload over an archive that is published under
    the same version and revision: the index and those who installed it know
    that one by its hash."""
    there = sorted(set(there) - set(allowed))
    if there:
        sys.exit(f"published already under this revision, raise it (or pass --replace): {', '.join(there)}")


def build(args):
    clean_or_exit()
    head = git("rev-parse", "HEAD")
    base, commits, subjects = staged_commits(head, args.staged)
    done = pushed(head, base, subjects)
    skip = {int(n) for n in args.skip.split(",") if n}
    only = [r for r in (args.only or "").split(",") if r]
    say(f"{done} of {len(commits)} staged commits are on main; skipping {sorted(skip) or 'none'}")
    replay = Replay(head, read_moves(Path(HERE.parent, "moves.txt").read_text()))
    recipes = Recipes(args.cache)
    first_files = dict(replay.files)
    first = recipes.load(first_files, [p for p in first_files if is_recipe(p)])
    first = {p: v for p, v in first.items() if "error" not in v}
    prefixes = None
    if only:
        tip = tree(args.staged)
        at = recipes.load(tip, [p for p in tip if is_recipe(p)])
        dirs = {str(Path(p).parent) + "/" for p, v in at.items() if "error" not in v and ref_of(v) in only}
        if len(dirs) != len(only):
            sys.exit(f"--only: found {sorted(dirs)}")
        prefixes = lambda path: any(path.startswith(d) for d in dirs)
    patches = Patches(args.patches, head) if args.patches else None
    stages, parent, packages = [], head, dict(first)
    for number in range(done + 1, len(commits) + 1):
        if number in skip:
            continue
        old = dict(replay.files)
        replay.apply(commits[number - 1], number, prefixes)
        if patches:
            patches.apply(replay, old, number)
        files = dict(replay.files)
        if files == old:
            if not only:
                say(f"staged commit {number} changes nothing")
            continue
        changed = [p for p in files if is_recipe(p) and old.get(p) != files[p]]
        packages = {p: v for p, v in packages.items() if p in files}
        packages.update(recipes.load(files, changed))
        message = None
        if only:
            names = ", ".join(sorted(Path(p).parent.name for p in changed))
            message = f"PKGS: Add {names} ahead of the other stages\n"
        parent = commit_tree(replay.write_tree(), parent, commits[number - 1], message)
        stages.append(
            {
                "number": number,
                "commit": parent,
                "files": files,
                "packages": dict(packages),
                "recipes": sorted(changed),
                "rebuild": "[rebuild]" in git("log", "-1", "--format=%B", commits[number - 1]),
            }
        )
    recipes.close()
    if patches:
        patches.finish(replay.files, prefixes)
    for note in replay.notes:
        say("  " + note)
    if args.published:
        published = json.loads(Path(args.published).read_text())
    else:
        published = api.published()
    jobs, needs, unpublished, absent = plan_jobs(stages, first, first_files, published)
    if absent:
        sys.exit(f"not in the registry when needed: { {k: sorted(v)[:3] for k, v in absent.items()} }")
    if unpublished:
        say(f"{len(unpublished)} package(s) from before these stages are not published:")
        for ref, by in sorted(unpublished.items(), key=lambda x: -len(x[1])):
            say(f"  {ref}: {len(by)} job(s) install it, such as {sorted(by)[0]}")
        if not args.allow_unpublished:
            sys.exit("finish those first, or pass --allow-unpublished (Zoi then takes their last published build)")
    refuse_replacing((j["ref"] for j in jobs if j["full"] in published.get(package_id(j["pkg"]), ())), args.replace)
    # What the trial built is the same on main as in its stage: not in jobs.
    todo = [j["n"] for j in jobs]
    choose_runners(jobs, needs, Durations(args.durations))
    git("reset", "-q", "--hard", parent)
    count = f"{len(todo)} build{'s' if len(todo) != 1 else ''}"
    what = "Try planned builds" if only else "Plan the rest of the staged rebuild"
    message = (
        f"CI: {what} ({count}) [planned-build] [rebuild] [abi-break]\n\n"
        "Made by scripts/staged/fast/plan.py. Each job starts once the builds it\n"
        "needs are published, and sees the registry as of right before its stage.\n"
    )
    info = {"trial": bool(only), "skipped": sorted(skip), "staged": git("rev-parse", args.staged)}
    tip = write_plan(head, jobs, needs, todo, [], info, message, args.cache, trial=bool(only))
    say(f"tip: {tip}")
    report(None)


# ── Follow-up pushes ──


def load_state():
    return json.loads(Path(git("rev-parse", "--show-toplevel"), REL, "state.json").read_text())


ACTIVE = {"created", "pending", "running", "preparing", "waiting_for_resource", "waiting_for_callback", "scheduled"}


def follow_up(jobs, needs, published, active, failed, ran=None):
    """Which jobs a new push builds, and which wait for a later one.

    published: built and complete. active: jobs of a pipeline that still runs,
    by status. failed: jobs that failed there for good. What waits (directly or
    not) for a failed job never runs in that pipeline, so it is free. `ran`:
    the needs that pipeline has, when repairs changed them since."""
    anc = ancestors(needs)
    old = ancestors(ran) if ran else anc
    blocked = {j for j in active if any(old[j] >> f & 1 for f in failed)}
    busy = set(active) - blocked - set(failed)
    todo, later = [], []
    for j in range(len(jobs)):
        if j in published or j in busy:
            continue
        # Needs a build of the running pipeline, or something that does.
        if any(a in busy for a in bits(anc[j]) if a not in published):
            later.append(j)
        else:
            todo.append(j)
    return todo, later, sorted(busy)


def changed_since(state, head, tip=None):
    """Repairs on main since the plan's commits, or since `tip`:
    ({job: [paths]}, {recipe: [paths]}), the second of packages that are not
    planned."""
    tip = tip or max(sorted({j["commit"] for j in state["jobs"]}), key=lambda c: int(git("rev-list", "--count", c)))
    lines = git("diff", "--no-renames", "--name-only", "--diff-filter=AMD", tip, head).split("\n")
    recipes = {str(Path(p).parent) + "/": p for p in tree(head) if is_recipe(p)}
    number = {j["recipe"]: j["n"] for j in state["jobs"]}
    planned, others = collections.defaultdict(list), collections.defaultdict(list)
    for path in filter(None, lines):
        # The innermost package directory a file is in.
        best = max((d for d in recipes if path.startswith(d)), key=len, default=None)
        if best is None:
            continue
        recipe = recipes[best]
        if recipe in number:
            planned[number[recipe]].append(path)
        else:
            others[recipe].append(path)
    return planned, others


def planned_pushes(state, head):
    """[(commit, {job number: full version it built})] of this plan's pushes."""
    out = []
    for c in git("log", "--reverse", "--format=%H", "-F", "--grep=[planned-build]", f"{state['base']}..{head}").split():
        try:
            at = json.loads(git("show", f"{c}:{REL}/state.json"))
        except ValueError:
            continue
        if at["base"] == state["base"]:
            out.append((c, {j["n"]: j["full"] for j in at["jobs"]}))
    return out


def outcome(results):
    """published, active or another status, of one job's runs, oldest first."""
    if any(r["status"] == "success" or (r["status"] == "failed" and r["allowed"]) for r in results):
        return "published"  # failed + allowed: exit code 42, an ABI break that was published
    status = results[-1]["status"]
    return "active" if status in ACTIVE else status


def read_runs(pushes, now, cache):
    """({job number: outcome}, {job number: commit of its last push}) of the
    builds of the versions the recipes have now."""
    runs, last = collections.defaultdict(list), {}

    def read(commit):
        return [(p, api.pipeline_jobs(p["id"], cache)) for p in api.pages(f"pipelines?sha={commit}")]

    with concurrent.futures.ThreadPoolExecutor(12) as pool:
        read_all = list(pool.map(read, [commit for commit, _ in pushes]))
    for (commit, full), pipelines in zip(pushes, read_all):
        if not pipelines:
            sys.exit(f"no pipeline for {commit[:8]} yet: wait for it")
        for p, jobs in pipelines:
            if p["status"] in ACTIVE and not any(j["child"] for j in jobs):
                sys.exit(f"pipeline {p['id']} has not started its builds yet: wait for them")
            for j in sorted(jobs, key=lambda j: j["id"]):
                n = now["by_name"].get(j["name"])
                if n is not None and full.get(n) == now["full"][n]:
                    runs[n].append(j)
                    last[n] = commit
    return {n: outcome(r) for n, r in runs.items()}, last


def failed_after_publishing(jobs, failed):
    """Failed jobs whose package is complete: they failed after the upload."""

    def complete(n):
        status, _, _ = api.ask(f"packages/generic/{marker(jobs[n])}")
        return status == 200

    with concurrent.futures.ThreadPoolExecutor(12) as pool:
        return {n for n, there in zip(failed, pool.map(complete, failed)) if there}


def repaired_below(state, head, now, unfixed, last, ready, elsewhere):
    """{job: [recipes]} of the failed jobs nobody changed whose fix can be in
    what they install: a package repaired since the push they failed in, which
    is published (planned: in `ready`, not planned: in `elsewhere`)."""
    view = View({p: v for p, v in now.items() if "error" not in v})
    since, out = {}, {}
    for n in unfixed:
        c = last[n]
        if c not in since:
            planned, others = changed_since(state, head, c)
            since[c] = {state["jobs"][d]["recipe"] for d in planned if d in ready} | (set(others) & elsewhere)
        installs = {view.path.get(node[0]) for node in view.closure(build_deps(now[state["jobs"][n]["recipe"]]))}
        found = sorted(since[c] & installs)
        if found:
            out[n] = found
    return out


def exactly_published(pkg):
    name, version = package_id(pkg), full_version(pkg)
    query = urllib.parse.urlencode({"package_type": "generic", "package_name": name, "package_version": version})
    found, _ = api.get(f"packages?{query}&per_page=100")
    return any(p["name"] == name and p["version"] == version for p in found)


def repair(args):
    clean_or_exit()
    head = git("rev-parse", "HEAD")
    state = load_state()
    if state["trial"]:
        sys.exit("the plan here is the trial's")
    jobs, needs = state["jobs"], [set(n) for n in state["needs"]]
    fixes, others = changed_since(state, head)
    files = tree(head)
    recipes = Recipes(args.cache)
    now = recipes.load(files, [p for p in files if is_recipe(p)])
    recipes.close()
    for j in jobs:
        pkg = now.get(j["recipe"])
        if pkg is None or "error" in pkg:
            sys.exit(f"{j['recipe']}: {pkg and pkg['error']}")
        j["pkg"] = pkg
        j["version"], j["full"] = pkg["version"], full_version(pkg)
    everywhere = [("*", path) for path in repaired_elsewhere(others, now, head)]
    known = {"by_name": {j["name"]: j["n"] for j in jobs}, "full": {j["n"]: j["full"] for j in jobs}}
    state_of, last = read_runs(planned_pushes(state, head), known, Path(args.cache).parent / "fast-pipelines")
    pick = lambda what: {n for n, o in state_of.items() if o == what}
    published, active, failed = pick("published"), pick("active"), pick("failed")
    complete = failed_after_publishing(jobs, sorted(failed))
    if complete:
        say(f"failed after they were published, not built again: {', '.join(jobs[n]['ref'] for n in sorted(complete))}")
    published, failed = published | complete, failed - complete
    # Repairs add and drop dependencies; needs among planned builds follow.
    ran = [set(n) for n in needs]
    update_needs(jobs, needs, [n for n in range(len(jobs)) if n not in published], now)
    todo, later, busy = follow_up(jobs, needs, published, active, failed, ran)
    unfixed = [n for n in todo if n in failed and n not in fixes]
    ready = published | (set(todo) - set(unfixed))
    elsewhere = {recipe for recipe, paths in others.items() if {("*", p) for p in paths} & set(everywhere)}
    below = repaired_below(state, head, now, unfixed, last, ready, elsewhere)
    if below:
        say("failed, and something they install was repaired since:")
        for n, found in sorted(below.items()):
            say(f"  {jobs[n]['recipe']}: {', '.join(found)}")
        unfixed = [n for n in unfixed if n not in below]
    if everywhere and unfixed:
        say("packages outside the plan were repaired; if that fixes a failed build here, pass --again")
    held = [n for n in todo if jobs[n]["ref"] in args.hold]
    if held:
        say(f"held back: {', '.join(jobs[n]['ref'] for n in held)}")
        above = ancestors(needs)
        todo = [n for n in todo if not any(n == h or above[n] >> h & 1 for h in held)]
    if unfixed and not args.again:
        # Build neither them nor what needs them.
        anc = ancestors(needs)
        hold = {n for n in todo if n in unfixed or any(anc[n] >> f & 1 for f in unfixed)}
        say(f"failed and not changed since (left out with {len(hold) - len(unfixed)} dependents; --again builds them):")
        for n in unfixed:
            say(f"  {jobs[n]['recipe']}")
        todo = [n for n in todo if n not in hold]
    say(f"{len(published)} published, {len(busy)} still being built, {len(later)} wait for those, {len(todo)} to build")
    if len(published) == len(jobs):
        sys.exit("everything is published: the plan is done")
    if not todo:
        sys.exit("nothing to build now")
    # A build of this plan that ran may have uploaded a part before it failed.
    new = [n for n in todo if n not in state_of]
    with concurrent.futures.ThreadPoolExecutor(12) as pool:
        there = [jobs[n]["ref"] for n, found in zip(new, pool.map(lambda n: exactly_published(jobs[n]["pkg"]), new)) if found]
    refuse_replacing(there, args.replace)
    choose_runners(jobs, needs, Durations(args.durations))
    message = (
        f"CI: Plan {len(todo)} repaired and blocked builds [planned-build] [rebuild] [abi-break]\n\n"
        "Made by scripts/staged/fast/plan.py repair.\n"
    )
    keep = {k: state[k] for k in ("trial", "skipped", "staged")}
    all_fixes = {tuple(f) for f in state["fixes"]} | {(n, p) for n, ps in fixes.items() for p in ps} | set(everywhere)
    all_fixes = sorted(all_fixes, key=str)
    say(f"tip: {write_plan(state['base'], jobs, needs, todo, all_fixes, keep, message, args.cache)}")


def repaired_elsewhere(others, now, head):
    """Files of packages outside the plan that changed on main since: planned
    builds see them too, once their build is published."""
    pushed, here = tree("origin/main"), tree(head)
    asked = [r for r in sorted(others) if "error" not in now[r]]
    with concurrent.futures.ThreadPoolExecutor(12) as pool:
        is_published = dict(zip(asked, pool.map(lambda r: exactly_published(now[r]), asked)))
    out = []
    for recipe, paths in sorted(others.items()):
        pkg = now[recipe]
        if "error" in pkg:
            sys.exit(f"{recipe}: {pkg['error']}")
        if pkg.get("zpa") is False or pkg.get("versions") or is_published[recipe]:
            out += paths
        elif pushed.get(recipe) != here.get(recipe):
            sys.exit(f"{recipe} is not planned: push it by itself first, a planned push would not build it")
        else:
            say(f"  {recipe}: {full_version(pkg)} is not published, planned builds keep seeing its old build")
    return out


def update_needs(jobs, needs, unbuilt, packages):
    """The needs of the builds still to do, as the recipes are now. Only builds
    planned before a job can be needed, which keeps the graph free of cycles."""
    view = View({p: v for p, v in packages.items() if "error" not in v})
    refs = {j["ref"]: j["n"] for j in jobs}
    root = parse_dep(BASE_PACKAGE)
    names = lambda ns: ", ".join(sorted(jobs[d]["ref"].rpartition("/")[2] for d in ns))
    for n in unbuilt:
        installs = {node[0] for node in view.closure(build_deps(jobs[n]["pkg"]) | {root})}
        now = {refs[ref] for ref in installs if ref in refs and refs[ref] < n}
        more, less = now - needs[n], needs[n] - now
        if more or less:
            what = [f"needs {names(more)} too"] * bool(more) + [f"no longer {names(less)}"] * bool(less)
            say(f"  {jobs[n]['ref']}: {'; '.join(what)}")
        needs[n] = now


# ── Numbers ──


def report(_):
    state = load_state()
    jobs, needs = state["jobs"], [set(n) for n in state["needs"]]
    build = state["build"]
    inside = set(build)
    cut = [n & inside if i in inside else set() for i, n in enumerate(needs)]
    minutes = [dict(j, minutes=j["minutes"] if j["n"] in inside else 0) for j in jobs]
    chain, _ = critical(minutes, cut)
    chain = [i for i in chain if i in inside]
    total = sum(jobs[i]["minutes"] for i in build)
    reduced, _ = reduce_needs_among(needs, build)
    say(f"jobs: {len(build)}, needs: {sum(map(len, reduced))}, most of one job: {max(map(len, reduced), default=0)}")
    say(f"job minutes (one run, no failures): {total:.0f}, charged {total * SHARE:.0f}")
    say(f"measured: {sum(jobs[i]['measured'] for i in build)} of {len(build)}; the others are estimates")
    say(f"runners: {dict(collections.Counter(jobs[i]['size'] for i in build))}")
    say(f"longest chain: {len(chain)} jobs, {sum(jobs[i]['minutes'] for i in chain) / 60:.1f} h")
    for i in chain:
        j = jobs[i]
        say(f"  {j['stage']:3} {j['ref']:45} {j['minutes']:5.1f} min {j['size']:8}{'' if j['measured'] else ' (estimate)'}")


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="command", required=True)
    cache = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache"), "zoi-agent-envs", "fast-recipes")
    for name, run in (("build", build), ("repair", repair), ("report", report)):
        c = sub.add_parser(name)
        c.set_defaults(run=run)
        c.add_argument("--cache", default=cache)
        c.add_argument("--durations", default=HERE / "durations.json")
        c.add_argument("--replace", action="append", default=[], metavar="REPO/NAME", help="build this one although its version and revision are published")
        if name == "build":
            c.add_argument("--staged", required=True)
            c.add_argument("--skip", default="", help="numbers of staged commits to leave out")
            c.add_argument("--patches", help="a directory of *.patch files for staged recipes")
            c.add_argument("--only", help="only these packages (repo/name), as a trial")
            c.add_argument("--published", help="a file api.py published wrote, instead of asking")
            c.add_argument("--allow-unpublished", action="store_true")
        if name == "repair":
            c.add_argument("--again", action="store_true", help="also build failed recipes nobody changed")
            c.add_argument("--hold", action="append", default=[], metavar="REPO/NAME", help="leave out this one, known to fail, and what needs it")
    args = p.parse_args()
    args.run(args)


if __name__ == "__main__":
    main()
