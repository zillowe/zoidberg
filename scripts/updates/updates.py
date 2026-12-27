#!/usr/bin/env python3
"""Turn entries of the "Packages Dashboard" issue into merge requests.

nvchecker-runner writes that issue, with a box per new upstream version. A box
ticked by someone who may merge to main asks for a merge request with exactly
that version; nothing else does. A person merges it. When it can't be made, the
box is unticked and the reason written next to it.

Two jobs do this, so that the one that meets upstream's files has no secrets:

  prepare  downloads the new sources, hashes them, checks their signatures and
           compares them with other distributions. Writes only a JSON file.
  open     has the token and the signing key. Never contacts upstream, and
           checks everything in that JSON, and who ticked, before it edits a
           recipe. Writes the answers in the issue.

Usage:
  python3 -I scripts/updates/updates.py prepare --output FILE
  python3 -I scripts/updates/updates.py show --input FILE   (as text)
  python3 -I scripts/updates/updates.py open --input FILE   (in CI)
  python3 -I scripts/updates/updates.py plan RECIPE...      (for build.sh)

For a trial without GitLab, `prepare` takes --dashboard FILE and
--merge-requests FILE instead of asking for them.

`open` needs PROJECT_ACCESS_TOKEN (scope api), CI_API_V4_URL and CI_PROJECT_ID,
and a Git checkout whose `origin` can be pushed to.
"""

import argparse
import bz2
import functools
import gzip
import hashlib
import json
import lzma
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import time
import tomllib
import urllib.error
import urllib.parse
import urllib.request
import zipfile
from datetime import date, datetime, timezone
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
BRANCH = "update/"
LABELS = "Action::Update"
AGENT = {"User-Agent": "zoidberg-updates"}
MAX_SOURCE = 1 << 30  # bytes, of one file
MAX_UNPACKED = 8 << 30  # of a file whose signature covers its contents
DIGESTS = {"sha512": 128, "sha256": 64}

# What `open` accepts. Nothing else of the JSON reaches a file or a command.
PACKAGE = re.compile(r"[a-z0-9][a-z0-9+._-]*(/[a-z0-9][a-z0-9+._-]*){1,4}")
VERSION = re.compile(r"[0-9][0-9A-Za-z._+-]{0,62}")
GROUP = re.compile(r"[a-z0-9-]{1,40}")


class Problem(Exception):
    """Why an update has to be done by hand."""


def log(*message):
    print(*message, file=sys.stderr, flush=True)


# ── Versions ──


def compare(a, b):
    """-1, 0 or 1, as scripts/advisories does."""
    a_parts, b_parts = (re.findall(r"\d+|[a-zA-Z]+", v) for v in (a, b))
    for i in range(max(len(a_parts), len(b_parts))):
        x = a_parts[i] if i < len(a_parts) else None
        y = b_parts[i] if i < len(b_parts) else None
        if x == y:
            continue
        if x is None or y is None:
            return -1 if x is None else 1
        if x.isdigit() != y.isdigit():
            return 1 if x.isdigit() else -1
        if x.isdigit():
            x, y = int(x), int(y)
        if x != y:
            return 1 if x > y else -1
    return 0


NEWEST = functools.cmp_to_key(compare)


def why_not(old, new):
    """Why no tick can make `new` the version after `old`, or None. As
    `whyNot` in nvchecker-runner, which gives such a version no box."""
    if re.fullmatch(r"[0-9a-f]{7,64}", new) and re.search(r"[a-f]", new):
        return "upstream's version is a commit, not a release"
    if not VERSION.fullmatch(new):
        return "upstream's version has an unusual form"
    if compare(new, old) <= 0:
        return "the recipe has this version or a newer one"
    return None


def numbers(version):
    return [int(n) for n in re.findall(r"\d+", version)]


# 2026.12, 202612 and 20261224.
DATES = ((1990, 2100), (199001, 210012), (19900101, 21001231))


def is_date(version):
    first = (numbers(version) or [0])[0]
    return any(low <= first <= high for low, high in DATES)


def marks(old, new):
    """What is not ordinary about going from `old` to `new`: shown to who
    ticks and who merges. As `marks` in nvchecker-runner."""
    found = []
    a, b = numbers(old), numbers(new)
    if not a or not b or is_date(old) != is_date(new):
        found.append("major version")
    elif not is_date(old):
        if a[0] != b[0] or (a[0] == 0 and len(a) > 2 and a[1:2] != b[1:2]):
            found.append("major version")
        else:
            # 2.56 to 2.98 or 2.44 to 2.90: a mistaken tag, or a development
            # series.
            x, y = next(((x, y) for x, y in zip(a, b) if x != y), (0, 0))
            if y - x > 15 and y > 1.5 * x:
                found.append("unusual jump")
    # Prereleases (1.0-rc2), and xl2tpd's 1.04 from long before its 1.3.21.
    # tzdata's 2026d and 2026e differ in a letter, and are written alike.
    words = [
        [w.lower() if len(w) > 1 else "a" for w in re.findall(r"[A-Za-z]+", v)]
        for v in (old, new)
    ]
    padded = [bool(re.search(r"(^|\D)0\d", v)) for v in (old, new)]
    if words[0] != words[1] or (padded == [False, True] and not is_date(new)):
        found.append("written differently: a prerelease or an old version?")
    return found


# ── Recipes ──


def recipe_of(package):
    """The recipe of `core/acl`: core/acl/acl.pkg.lua."""
    if not PACKAGE.fullmatch(package) or ".." in package:
        raise Problem("its name has an unusual form")
    path = ROOT / package / f"{package.rsplit('/', 1)[1]}.pkg.lua"
    if not path.is_file() or not path.resolve().is_relative_to(ROOT):
        raise Problem("it has no recipe under its own name")
    return path


def version_of(text):
    found = re.findall(r'\bZOI\.VERSION or "([^"\n]+)"', text)
    if len(set(found)) != 1 or text.count(f'"{found[0]}"') != 1:
        raise Problem("its version is not a plain one")
    return found[0]


def edit(text, old, new, hashes):
    """The recipe's text with the new version and hashes, and revision 1."""
    if version_of(text) != old:
        raise Problem("the recipe has another version by now")
    text = text.replace(f'ZOI.VERSION or "{old}"', f'ZOI.VERSION or "{new}"')
    for before, after in hashes:
        if text.count(before) != 1:
            raise Problem("a source's hash is not in the recipe exactly once")
        text = text.replace(before, after)
    text, revisions = re.subn(r'(\brevision = )"\d+"', r'\1"1"', text)
    if revisions > 1:
        raise Problem("it has more than one revision")
    return text


def zoi(*arguments):
    return subprocess.run(
        ["zoi", *arguments],
        cwd=ROOT,
        text=True,
        capture_output=True,
        check=False,
        stdin=subprocess.DEVNULL,
    )


def sources_of(recipe, version):
    result = zoi(
        "package", "inspect", "--offline", "--json",
        "--version-override", version, str(recipe),
    )  # fmt: skip
    try:
        return json.loads(result.stdout[result.stdout.index("{") :]).get("sources") or []
    except ValueError:
        raise Problem("its sources can't be read") from None


def as_list(value):
    return [value] if isinstance(value, str) else list(value or [])


# ── Downloads ──


class HttpsOnly(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        if not newurl.startswith("https://"):
            raise urllib.error.URLError("redirected to an address without https")
        return super().redirect_request(req, fp, code, msg, headers, newurl)


OPENER = urllib.request.build_opener(HttpsOnly)


class Downloads:
    """Fetches files, up to a limit for the whole run."""

    def __init__(self, limit):
        self.left = limit
        self.silent = set()  # hosts that didn't answer

    def file(self, urls, target, limit=MAX_SOURCE, timeout=120):
        """Saves the first address that answers. Returns it and the hashes."""
        error = "no https address"
        for url in as_list(urls):
            if not url.startswith("https://"):
                continue
            digests, size = {name: hashlib.new(name) for name in DIGESTS}, 0
            try:
                req = urllib.request.Request(url, headers=AGENT)
                with OPENER.open(req, timeout=timeout) as response, open(target, "wb") as f:
                    while chunk := response.read(1 << 20):
                        size += len(chunk)
                        self.left -= len(chunk)
                        if size > limit or self.left < 0:
                            raise Problem("its sources are too large for this job")
                        f.write(chunk)
                        for digest in digests.values():
                            digest.update(chunk)
            except (OSError, ValueError) as e:
                error = f"{url}: {e}"
                if isinstance(e, urllib.error.HTTPError):
                    e.close()
                continue
            if size:
                return url, {name: d.hexdigest() for name, d in digests.items()}
            error = f"{url}: empty"
        raise Problem(f"a file can't be downloaded ({error})")

    def text(self, url):
        """A small text file, "" when there is none, None when the server
        doesn't answer. Asked no further then: it would hold up the run."""
        host = url.split("/")[2]
        if host in self.silent:
            return None
        with tempfile.NamedTemporaryFile() as f:
            try:
                self.file(url, f.name, 1 << 20, 20)
            except Problem as e:
                if re.search(r"HTTP Error 4(0[34]|10)", str(e)):
                    return ""
                log(f"  {e}")
                self.silent.add(host)
                return None
            return Path(f.name).read_text(encoding="utf-8", errors="replace")


# ── Signatures ──


def unpacked(path):
    """The contents of a compressed file, piece by piece."""
    with open(path, "rb") as f:
        magic = f.read(6)
    opener = {b"\xfd7zXZ\x00": lzma.open, b"BZh": bz2.open, b"\x1f\x8b": gzip.open}
    for start, open_ in opener.items():
        if magic.startswith(start):
            with open_(path) as f:
                yield from iter(lambda: f.read(1 << 20), b"")
            return
    raise Problem("its signature covers contents this job can't unpack")


def verify(source, file, url, recipe, downloads, work):
    """Checks a source's signature with the recipe's keys, or raises.
    Returns the fingerprint of the key that made it."""
    fingerprints = []
    home = Path(tempfile.mkdtemp(dir=work))
    home.chmod(0o700)
    gpg = ["gpg", "--homedir", str(home), "--batch", "--no-tty", "--no-autostart"]
    gpg += ["--no-auto-key-retrieve", "--no-auto-key-locate", "--trust-model", "always"]
    for key in source["keys"]:
        key = re.sub(r"\s", "", key).upper()
        files = [recipe.parent / f"{d}/{key}.asc" for d in ("keys/pgp", "keys")]
        files = [f for f in files if f.is_file()]
        if not re.fullmatch(r"[0-9A-F]{40}|[0-9A-F]{64}", key) or not files:
            continue  # another kind, or a key only Zoi has
        subprocess.run([*gpg, "--import", str(files[0])], capture_output=True, check=False)
        fingerprints.append(key)
    if not fingerprints:
        raise Problem("this job can't use its signing key")
    signature = work / "signature"
    addresses = [url + s if s.startswith(".") else s for s in as_list(source["sig"])]
    downloads.file(addresses, signature, 1 << 20)
    process = subprocess.Popen(
        [*gpg, "--status-fd", "1", "--verify", str(signature), "-"],
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
    )
    try:
        if source.get("sig_decompressed"):
            left = MAX_UNPACKED
            for piece in unpacked(file):
                left -= len(piece)
                if left < 0:
                    raise Problem("its sources are too large for this job")
                process.stdin.write(piece)
        else:
            with open(file, "rb") as f:
                while piece := f.read(1 << 20):
                    process.stdin.write(piece)
    except BrokenPipeError:
        pass  # gpg gave up: its status says why
    except (EOFError, OSError, lzma.LZMAError):
        raise Problem("a source can't be unpacked for its signature") from None
    finally:
        try:
            process.stdin.close()
        except BrokenPipeError:
            pass
        status = process.stdout.read().decode(errors="replace")
        process.stdout.close()
        process.wait()
    # GOODSIG alone names a key ID; VALIDSIG ends with the primary key.
    valid = re.findall(r"^\[GNUPG:\] VALIDSIG .* ([0-9A-F]{40,64})$", status, re.M)
    good = len(re.findall(r"^\[GNUPG:\] GOODSIG ", status, re.M))
    if process.returncode or good != 1 or len(valid) != 1 or valid[0] not in fingerprints:
        raise Problem("**its signature is not a good one of the recipe's key**")
    return valid[0]


# ── Other distributions ──


def names_elsewhere(package):
    """What Arch Linux and Fedora may call `core/python/idna`."""
    *_, parent, name = package.split("/")
    names = [name]
    if len(package.split("/")) > 2:
        names.insert(0, f"{parent}-{name}")
    return [n for n in names if re.fullmatch(r"[a-z0-9._-]+", n)]


def arch_sums(text):
    """The (file name, address, digest name, digest) of a .SRCINFO."""
    fields = {}
    for key, value in re.findall(r"^\s*(\w+) = (.+)$", text.split("\npkgname")[0], re.M):
        fields.setdefault(key, []).append(value)
    for digest in DIGESTS:
        for source, value in zip(fields.get("source", []), fields.get(f"{digest}sums", [])):
            name, _, address = source.rpartition("::")
            yield name or address.rsplit("/", 1)[-1], address, digest, value


def second_source(package, version, url, digests, downloads):
    """Where else the same file has the same hash, or None. Raises when a
    distribution has another hash for it."""
    name = url.rsplit("/", 1)[-1]
    found = []
    for other in names_elsewhere(package):
        text = downloads.text(
            f"https://gitlab.archlinux.org/archlinux/packaging/packages/{other}/-/raw/main/.SRCINFO"
        )
        if text and "pkgbase" in text:
            for file, address, digest, value in arch_sums(text):
                # A name without the version may be another release's file.
                if address == url or (file == name and version in name):
                    found.append(("Arch Linux", digest, value))
            break
    for other in names_elsewhere(package):
        text = downloads.text(
            f"https://src.fedoraproject.org/rpms/{other}/raw/rawhide/f/sources"
        )
        if text and "SHA512 (" in text:
            for file, value in re.findall(r"^SHA512 \((.+)\) = (\w+)$", text, re.M):
                if file == name and version in name:
                    found.append(("Fedora", "sha512", value))
            break
    same = []
    for where, digest, value in found:
        if len(value) != DIGESTS[digest]:
            continue  # SKIP
        if value.lower() != digests[digest]:
            raise Problem(f"**{where} has another hash for the same file**")
        same.append(where)
    return " and ".join(dict.fromkeys(same)) or None


# ── Preparing ──


def prepare_package(package, new, since, downloads):
    """What changes in a recipe for version `new`, and what was checked."""
    recipe = recipe_of(package)
    text = recipe.read_text(encoding="utf-8")
    old = version_of(text)
    if reason := why_not(old, new):
        raise Problem(reason)
    before, after = sources_of(recipe, old), sources_of(recipe, new)
    if not before or len(before) != len(after):
        raise Problem("its sources can't be read")
    hashes, files, patched = [], [], None
    for source, updated in zip(before, after):
        if source.get("url") == updated.get("url"):
            continue
        kinds = [d for d in DIGESTS if source.get(d)]
        if not kinds:
            raise Problem("a source has no hash of its own")
        with tempfile.TemporaryDirectory() as work:
            work = Path(work)
            url, digests = downloads.file(updated["url"], work / "source")
            key = None
            if updated.get("sig"):
                if not updated.get("keys"):
                    raise Problem("a source has a signature but no key")
                key = verify(updated, work / "source", url, recipe, downloads, work)
            same = second_source(package, new, url, digests, downloads)
            if not files:
                patched = try_patches(recipe, text, work, source, kinds[0], downloads)
        for kind in kinds:
            if digests[kind] == source[kind]:
                raise Problem("the new source is the same file as the old one")
            hashes.append([source[kind], digests[kind]])
        files.append(
            {"url": url, "key": key, "same": same, "answered": not downloads.silent}
        )
    if not files:
        raise Problem("its sources don't depend on the version")
    edited = edit(text, old, new, hashes)
    # The old version may be in comments, or in what is only right for it.
    lines = [n for n, l in enumerate(edited.splitlines(), 1) if old in l]
    lint(recipe, text, edited)
    return {
        "package": package,
        "old": old,
        "new": new,
        "since": since,
        "hashes": hashes,
        "files": files,
        "lines": lines[:20],
        "patches": patched,
    }


# ── Patches ──


def unpack(archive, target):
    """Unpacks an archive. Returns the directory its files are in."""
    target.mkdir()
    size = 0
    if zipfile.is_zipfile(archive):
        with zipfile.ZipFile(archive) as z:
            size = sum(i.file_size for i in z.infolist())
            if size < MAX_UNPACKED:
                z.extractall(target)
    else:
        with tarfile.open(archive) as tar:
            for member in tar:
                size += member.size
                if size > MAX_UNPACKED:
                    break
                tar.extract(member, target, filter="data")
    if size > MAX_UNPACKED:
        raise Problem("its sources are too large for this job")
    entries = list(target.iterdir())
    return entries[0] if len(entries) == 1 and entries[0].is_dir() else target


def failing_patch(patches, archive, target):
    """The first patch that doesn't apply, one after the other, or None."""
    directory = unpack(archive, target)
    for patch in patches:
        command = ["patch", "-Np1", "--batch", "-d", str(directory), "-i", str(patch)]
        if subprocess.run(command, capture_output=True, check=False).returncode:
            return patch.name
    return None


def try_patches(recipe, text, work, source, kind, downloads):
    """Whether the recipe's patches fit the new source: None without patches,
    "apply", or "unknown". Raises when one doesn't, though it fits the old."""
    patches = sorted((recipe.parent / "patches").rglob("*.patch"))
    named = [p for p in patches if p.name in text]
    patches = sorted(named, key=lambda p: text.index(p.name)) or patches
    if not patches:
        return None
    if not shutil.which("patch"):
        return "unknown"
    try:
        failed = failing_patch(patches, work / "source", work / "new")
        if not failed:
            return "apply"
        # The recipe may apply them in its own way: only a patch that this
        # trial can apply to the old source says something.
        _, digests = downloads.file(source["url"], work / "old-source")
        if digests[kind] != source[kind]:
            return "unknown"
        if failing_patch(patches, work / "old-source", work / "old"):
            return "unknown"
    except (Problem, OSError, EOFError, tarfile.TarError, zipfile.BadZipFile, lzma.LZMAError):
        return "unknown"
    raise Problem(f"the patch {failed} does not apply to it")


def lint(recipe, text, edited):
    """Refuses an edit that Zoi's recipe checks complain about."""
    try:
        recipe.write_text(edited, encoding="utf-8")
        after = zoi("package", "doctor", "--offline", str(recipe)).returncode
        recipe.write_text(text, encoding="utf-8")
        if after and not zoi("package", "doctor", "--offline", str(recipe)).returncode:
            raise Problem("the changed recipe fails `zoi package doctor`")
    finally:
        recipe.write_text(text, encoding="utf-8")


# ── The dashboard ──

# - [x] <!-- update=core/nano@9.4 --> @core/nano: `9.3` → `9.4`, first seen
# 2026-12-20 <!-- note -->— !12 is open
# (one line). nvchecker-runner writes it, and keeps a tick and the note as long
# as the entry is there. `update=group:kde-gear@26.12.1` stands for a group.
ENTRY = re.compile(
    r"^- \[(?P<box>[ xX])\] <!-- update=(?P<key>(?P<target>[^\s@]+)@(?P<new>[^\s@]+)) --> "
    r"@?(?P<label>[^\s:]+)(?: \(\d+ packages\))?: `(?P<old>[^`]+)` → `(?P<shown>[^`]+)`"
    r"[^<]*, first seen (?P<since>\d{4}-\d\d-\d\d)(?: <!-- note -->(?P<note>.*))?$",
    re.M,
)


def entries(body):
    """The dashboard's boxes, by key. Only those whose hidden part is what the
    line shows."""
    found = {}
    for match in ENTRY.finditer(body.replace("\r", "")):
        entry = match.groupdict()
        entry["ticked"] = entry["box"] != " "
        if entry["shown"] == entry["new"] and entry["label"] == entry["target"].removeprefix("group:"):
            found.setdefault(entry["key"], entry)
    return found


def answer(body, key, text, untick):
    """The dashboard with `text` next to an entry."""

    def change(match):
        if match["key"] != key:
            return match[0]
        line = match[0].split(" <!-- note -->")[0]
        return ("- [ ]" + line[5:] if untick else line) + f" <!-- note -->— {text}"

    return ENTRY.sub(change, body.replace("\r", ""))


def members_of(group):
    """The packages of a group: listed, or by the address of their source."""
    members = list(group.get("members", []))
    if address := group.get("source"):
        for recipe in ROOT.glob("*/**/*.pkg.lua"):
            if address in recipe.read_text(encoding="utf-8", errors="replace"):
                members.append(recipe.parent.relative_to(ROOT).as_posix())
    without = group.get("without", [])
    return sorted(m for m in dict.fromkeys(members) if m not in without)


def load_config():
    """updates.toml, with every group's members found."""
    config = tomllib.loads((HERE / "updates.toml").read_text(encoding="utf-8"))
    for group in config["group"]:
        group["members"] = members_of(group)
    return config


def requested(ticked, groups):
    """What the ticked entries ask for, as (target, {package: version},
    {package: first seen}, keys). A group whose members have the same version
    has one entry; the ticked members of another go together."""
    member_of = {m: g["name"] for g in groups.values() for m in g["members"]}
    result = {}
    for entry in ticked:
        target, new, since = entry["target"], entry["new"], entry["since"]
        packages = [target]
        if target.startswith("group:"):
            group = groups.get(target[6:])
            if not group or not group.get("same_version"):
                raise Problem(f"there is no group {target}")
            packages = [
                m
                for m in group["members"]
                if version_of(recipe_of(m).read_text(encoding="utf-8")) != new
            ]
        elif target in member_of:
            target = f"group:{member_of[target]}"
        versions, dates, keys = result.setdefault(target, ({}, {}, []))
        versions.update(dict.fromkeys(packages, new))
        dates.update(dict.fromkeys(packages, since))
        keys.append(entry["key"])
    return [(target, *rest) for target, rest in result.items()]


def branch_of(target, versions, groups):
    """update/core-acl/2.4.1, update/group-gnome/1f0c2a9b."""
    slug = target.replace(":", "-").replace("/", "-")
    if target.startswith("group:") and not groups[target[6:]].get("same_version"):
        text = json.dumps(sorted(versions.items()))
        last = hashlib.sha256(text.encode()).hexdigest()[:8]
    else:
        last = next(iter(versions.values()))
    # `..` and a dot at the end can't be in a branch's name.
    return f"{BRANCH}{slug}/{last.replace('..', '.').rstrip('.')}"


def prepare(arguments, config):
    if arguments.dashboard:
        body = Path(arguments.dashboard).read_text(encoding="utf-8")
        requests = json.loads(Path(arguments.merge_requests or os.devnull).read_text() or "[]")
    else:
        gitlab = GitLab(config)
        body = gitlab.dashboard()["description"]
        requests = gitlab.merge_requests()
    shown = entries(body)
    result = {"format": 2, "updates": [], "answers": []}

    def say(keys, kind, what=None):
        log(f"  {kind} {what or ''}")
        result["answers"] += [{"key": key, "kind": kind, "what": what} for key in keys]

    # Of two ticked versions of a package, the newer one.
    ticked = {}
    for entry in sorted(shown.values(), key=lambda e: NEWEST(e["new"])):
        if entry["ticked"]:
            if older := ticked.get(entry["target"]):
                say([older["key"]], "failed", f"{entry['new']} is ticked too")
            ticked[entry["target"]] = entry
    groups = {g["name"]: g for g in config["group"]}
    known = {mr["source_branch"]: mr for mr in requests}
    open_ = {b: mr for b, mr in known.items() if mr["state"] == "opened"}
    room = config["open_limit"] - len(open_)
    downloads = Downloads(int(config["max_download_gib"] * (1 << 30)))
    wanted = []
    for entry in ticked.values():
        try:
            for package in (entry["target"], *groups.get(entry["target"][6:], {}).get("members", ())):
                if reason := config["by_hand"].get(package):
                    raise Problem(f"by hand: {reason}")
            requested([entry], groups)
            wanted.append(entry)
        except Problem as e:
            say([entry["key"]], "failed", str(e))
    for target, versions, dates, keys in requested(wanted, groups):
        log(f"{target}...")
        if not versions:
            say(keys, "failed", "the recipes have this version")
            continue
        branch = branch_of(target, versions, groups)
        before = known.get(branch)
        if before and before["state"] == "closed":
            # Ticked again after this job said so: a new one.
            if not all("was closed" in (shown[k]["note"] or "") for k in keys):
                say(keys, "closed", before["iid"])
                continue
        elif before:
            say(keys, "open" if before["state"] == "opened" else "merged", before["iid"])
            continue
        earlier = [mr["iid"] for b, mr in open_.items() if b.rsplit("/", 1)[0] == branch.rsplit("/", 1)[0]]
        if earlier:
            say(keys, "waits", earlier[0])
            continue
        if room <= 0:
            say(keys, "full")
            continue
        try:
            changes = []
            for package, version in versions.items():
                try:
                    changes.append(prepare_package(package, version, dates[package], downloads))
                except Problem as e:
                    raise Problem(f"{package}: {e}" if len(versions) > 1 else str(e)) from None
        except Problem as e:
            say(keys, "failed", str(e))
            continue
        except (KeyError, TypeError, ValueError, AttributeError) as e:
            # One odd recipe or entry doesn't stop the others.
            log(f"  unexpected: {e!r}")
            say(keys, "failed", "the job failed on it, see the log of updates-prepare")
            continue
        room -= 1
        members = groups[target[6:]]["members"] if target.startswith("group:") else []
        left = {e["target"] for e in shown.values()} & set(members) - versions.keys()
        result["updates"].append(
            {"target": target, "keys": keys, "changes": changes, "left": sorted(left)}
        )
    Path(arguments.output).write_text(json.dumps(result, indent=1), encoding="utf-8")
    used = config["max_download_gib"] * (1 << 30) - downloads.left
    log(f"{len(result['updates'])} prepared; downloaded {used / 1e6:.1f} MB")


# ── Checking what `prepare` wrote ──


def need(condition, what):
    if not condition:
        raise RuntimeError(f"updates.json: {what}")


def checked(data, config):
    """The updates, after checking the form of everything that is used."""
    need(isinstance(data, dict) and data.get("format") == 2, "unknown format")
    groups = {g["name"]: g for g in config["group"]}
    for update in data["updates"]:
        target, changes, keys = update["target"], update["changes"], update["keys"]
        need(isinstance(target, str) and isinstance(changes, list) and changes, "form")
        packages = {c["package"]: c["new"] for c in changes}
        need(len(packages) == len(changes), "twice the same")
        # The keys, whose ticks are looked at, ask for exactly these versions.
        if target.startswith("group:"):
            group = groups.get(target[6:])
            need(group and packages.keys() <= set(group["members"]), "group")
        if target.startswith("group:") and group.get("same_version"):
            need(len(keys) == 1 and set(packages.values()) == {keys[0].partition("@")[2]}, "keys")
            need(keys[0].partition("@")[0] == target, "keys")
        else:
            need(target.startswith("group:") or packages.keys() == {target}, "package")
            need(sorted(keys) == sorted(f"{p}@{v}" for p, v in packages.items()), "keys")
        need(all(PACKAGE.fullmatch(p) for p in update["left"]), "left")
        for change in changes:
            need(change["package"] not in config["by_hand"], "by hand")
            recipe_of(change["package"])
            need(VERSION.fullmatch(change["old"]), "version")
            need(not why_not(change["old"], change["new"]), "version")
            date.fromisoformat(change["since"])
            need(change["hashes"] and change["files"], "no source")
            for pair in change["hashes"]:
                need(len(pair) == 2 and len(pair[0]) == len(pair[1]), "hash")
                need(len(pair[0]) in DIGESTS.values(), "hash")
                need(all(re.fullmatch(r"[0-9a-f]+", h) for h in pair), "hash")
            for file in change["files"]:
                need(isinstance(file["answered"], bool), "answered")
                need(re.fullmatch(r"https://[!-~]{1,500}", file["url"]), "address")
                need(not re.search(r"[`<>|\\]", file["url"]), "address")
                need(re.fullmatch(r"[0-9A-F]{40,64}", file["key"] or "0" * 40), "key")
                need(re.fullmatch(r"[A-Z][A-Za-z ]{1,40}", file["same"] or "None"), "second")
            need(all(isinstance(n, int) for n in change["lines"]), "lines")
            need(change["patches"] in (None, "apply", "unknown"), "patches")
    for reply in data["answers"]:
        need(reply["kind"] in (*REPLIES, "failed"), "answer")
        need(reply["kind"] == "failed" or isinstance(reply["what"], int | None), "answer")
    return data


# What is written next to an entry, and whether its box is unticked.
REPLIES = {
    "open": ("!{} is open", False),
    "merged": ("!{} was merged", False),
    "closed": ("!{} was closed. Tick again for a new one.", True),
    "waits": ("waits until !{} is merged or closed", False),
    "full": ("waits: too many merge requests are open", False),
}


def reply_text(kind, what):
    """The text next to an entry, with nothing in it GitLab would act on."""
    if kind in REPLIES:
        text, untick = REPLIES[kind]
        return text.format(what), untick
    what = re.sub(r"[^ -~]|[<>@#!$%~\\\[\]`*_|]", "", str(what)).strip()[:300]
    return f"**no merge request**: {what.rstrip('.')}. Tick again to retry.", True


def marks_of(update):
    """Worked out again, not taken from the JSON."""
    found = [m for c in update["changes"] for m in marks(c["old"], c["new"])]
    return list(dict.fromkeys(found))


def title_of(update):
    changes = update["changes"]
    versions = {c["new"] for c in changes}
    if update["target"].startswith("group:"):
        what = f"PKGS({update['target'][6:]}): Update "
        what += f"to {versions.pop()}" if len(versions) == 1 else f"{len(changes)} packages"
    else:
        name = changes[0]["package"].rsplit("/", 1)[1]
        what = f"PKGS({name}): Update to {changes[0]['new']}"
    return what + "".join(f" [{m.split(':')[0]}]" for m in marks_of(update))


def description_of(update, config, today=None):
    """The merge request's text: what was checked, and what was not."""
    today = today or datetime.now(timezone.utc).date()
    changes = update["changes"]
    files = [f for c in changes for f in c["files"]]
    lines = []
    for mark in marks_of(update):
        lines.append(f"**{mark[0].upper()}{mark[1:]}.** Read the release notes closely.\n")
    ages = {c["package"]: (today - date.fromisoformat(c["since"])).days for c in changes}
    youngest = min(ages.values())
    if youngest < config["new_days"]:
        when = ["today", "yesterday"][youngest] if 0 <= youngest < 2 else f"{youngest} days ago"
        lines.append(
            f"⚠ **First seen only {when}.** A harmful release is often found out in its "
            "first days. Look for news about it, or wait, before you merge.\n"
        )
    lines += [
        "| Package | From | To | First seen | Signature | Same hash at |",
        "| --- | --- | --- | --- | --- | --- |",
    ]
    for change in changes:
        keys = sorted({f["key"][-16:] for f in change["files"] if f["key"]})
        others = sorted({f["same"] for f in change["files"] if f["same"]})
        asked = all(f["answered"] for f in change["files"])
        nowhere = "not found" if asked else "a server did not answer"
        lines.append(
            f"| `@{change['package']}` | `{change['old']}` | `{change['new']}` "
            f"| {change['since']}, {ages[change['package']]} days ago "
            f"| {'good, `' + '`, `'.join(keys) + '`' if keys else 'none'} "
            f"| {', '.join(others) or nowhere} |"
        )
    lines.append("\nOnly the version, the revision and the hashes changed.")
    unproven = sum(1 for f in files if not f["key"] and not f["same"])
    if unproven:
        lines.append(
            f"\n**{unproven} of {len(files)} files are vouched for by nothing but "
            "the server they came from**: no signature, and no hash of the same "
            "file at Arch Linux or Fedora (they may use another one, or be behind)."
        )
    if update["left"]:
        names = ", ".join(f"`{p}`" for p in update["left"][:40])
        lines.append(f"\n**Not in here, as they were not ticked**, but of the same group: {names}")
    lines.append("\nBefore merging:\n")
    lines.append("- [ ] The release notes: new dependencies, removed options, a new licence")
    for state, text in (
        ("apply", "Whether the patches are still needed (they apply)"),
        ("unknown", "Whether the patches still apply (this job can't tell)"),
    ):
        if patched := [f"`{c['package']}`" for c in changes if c["patches"] == state]:
            lines.append(f"- [ ] {text}: {', '.join(patched[:20])}")
    if mentioned := [c for c in changes if c["lines"]]:
        names = ", ".join(
            f"`{c['package']}` line {', '.join(map(str, c['lines']))}" for c in mentioned[:20]
        )
        lines.append(f"- [ ] The old version is still named in {names}")
    lines.append("- [ ] Comments in the recipe that say where the old hash was compared")
    lines.append("- [ ] The build job: its tests, its dependents and `abi-diff`")
    if len(changes) > 1:
        lines.append(
            "\nAfter the merge, main builds these side by side against what is "
            "published. If they need each other's new version, they have to go "
            "through a staged push instead."
        )
    lines.append("\nFiles:\n")
    lines += [f"- {f['url']}" for f in files[:60]]
    if len(files) > 60:
        lines.append(f"- and {len(files) - 60} more")
    return "\n".join(lines)


def show(data, config):
    for update in checked(data, config)["updates"]:
        print(f"# {title_of(update)}\n\n{description_of(update, config)}\n")
    for reply in data["answers"]:
        print(f"{reply['key']}: {reply_text(reply['kind'], reply['what'])[0]}")


# ── GitLab ──


# "marked the checklist item **update=core/nano@9.4 @core/nano: 9.3 → 9.4, first
# seen 2026-12-20** as completed", with backslashes before punctuation.
TICKED = re.compile(
    r"marked the checklist item \*\*\s*update=(?P<key>\S+) .*\*\* as (?P<state>completed|incomplete)",
    re.S,
)


class GitLab:
    """The registry's project. Only reads without a token."""

    def __init__(self, config):
        self.config = config
        api = os.environ.get("CI_API_V4_URL", "https://gitlab.com/api/v4")
        self.api = api
        self.url = f"{api}/projects/{os.environ.get('CI_PROJECT_ID', config['project'])}"
        token = os.environ.get("PROJECT_ACCESS_TOKEN")
        self.headers = {"PRIVATE-TOKEN": token} if token else {}
        self.main = os.environ.get("CI_DEFAULT_BRANCH", "main")

    def call(self, path, data=None, method=None, missing_ok=False):
        url = path if path.startswith("https://") else f"{self.url}/{path}"
        body = json.dumps(data).encode() if data is not None else None
        headers = {**AGENT, "Content-Type": "application/json", **self.headers}
        for attempt in range(4):
            try:
                req = urllib.request.Request(url, body, headers, method=method)
                with OPENER.open(req, timeout=60) as response:
                    return json.load(response)
            except urllib.error.HTTPError as e:
                error = e
                if e.code == 404 and missing_ok:
                    return None
                if e.code not in (408, 429) and (e.code < 500 or data is not None):
                    break
            except (OSError, ValueError) as e:
                error = e
                if data is not None:
                    break  # it may have been done: never twice
            time.sleep(3 * 2**attempt)
        raise RuntimeError(f"{method or 'GET'} {url.split('?')[0]}: {error}")

    def pages(self, path):
        page = 1
        while rows := self.call(f"{path}&per_page=100&page={page}"):
            yield from rows
            if len(rows) < 100:
                return
            page += 1

    def dashboard(self):
        """The issue, only as nvchecker-runner's bot made it."""
        title, author = self.config["dashboard"]["title"], self.config["dashboard"]["author"]
        search = urllib.parse.quote(title)
        for issue in self.pages(f"issues?state=opened&in=title&search={search}"):
            if issue["title"] == title and issue["author"]["id"] == author:
                return issue
        raise RuntimeError(f"no issue {title!r} by user {author} (see updates.toml)")

    def tickers(self, iid, keys):
        """Who ticked each entry last, as (user ID, name). GitLab notes every
        tick with its author; nobody can write or change such a note. An entry
        that was ticked in another way, such as by editing the whole text in
        the same go, has none."""
        found, missing = {}, set(keys)
        for note in self.pages(f"issues/{iid}/notes?sort=desc&order_by=created_at"):
            if not missing:
                break
            match = note["system"] and TICKED.fullmatch(note["body"].replace("\\", ""))
            if match and match["key"] in missing:
                missing.remove(match["key"])
                if match["state"] == "completed":
                    found[match["key"]] = (note["author"]["id"], note["author"]["username"])
        return found

    def may_merge(self, user):
        """Whether a user may merge to main."""
        if user in (self.config["dashboard"]["author"], self.call(f"{self.api}/user")["id"]):
            return False  # the bots only carry ticks on
        member = self.call(f"members/all/{user}", missing_ok=True)
        if not member or member["state"] != "active":
            return False
        rules = self.call(f"protected_branches/{self.main}")["merge_access_levels"]
        return any(
            rule["user_id"] == user
            if rule.get("user_id")
            else not rule.get("group_id") and 0 < rule["access_level"] <= member["access_level"]
            for rule in rules
        )

    def merge_requests(self):
        """This job's merge requests, in any state, newest first."""
        label = urllib.parse.quote(LABELS)
        rows = self.pages(f"merge_requests?state=all&labels={label}")
        found = {}
        for mr in rows:
            if (
                mr["source_branch"].startswith(BRANCH)
                and mr["source_project_id"] == mr["target_project_id"]
            ):
                found.setdefault(mr["source_branch"], mr)
        return list(found.values())


def git(*command):
    result = subprocess.run(
        ["git", *command], cwd=ROOT, text=True, capture_output=True, check=False
    )
    if result.returncode:
        raise RuntimeError(f"git {command[0]}: {result.stderr.strip()[-500:]}")
    return result.stdout


def open_requests(data, config):
    """Edits, signs, pushes and opens, and answers next to the entries."""
    checked(data, config)
    gitlab = GitLab(config)
    groups = {g["name"]: g for g in config["group"]}
    issue = gitlab.dashboard()
    ticked = {k for k, e in entries(issue["description"]).items() if e["ticked"]}
    tickers = gitlab.tickers(issue["iid"], {k for u in data["updates"] for k in u["keys"]})
    allowed = {user: gitlab.may_merge(user) for user, _ in tickers.values()}
    known = {mr["source_branch"]: mr["state"] for mr in gitlab.merge_requests()}
    room = config["open_limit"] - sum(state == "opened" for state in known.values())
    answers = [(a["key"], *reply_text(a["kind"], a["what"])) for a in data["answers"]]
    for update in data["updates"]:
        versions = {c["package"]: c["new"] for c in update["changes"]}
        branch = branch_of(update["target"], versions, groups)
        if not ticked.issuperset(update["keys"]):
            log(f"{branch}: not ticked any more")
            continue
        refused = []
        for key in update["keys"]:
            user, name = tickers.get(key, (None, None))
            if not user:
                refused.append((key, "GitLab has no note of who ticked it"))
            elif not allowed[user]:
                refused.append((key, f"{name} ticked it, who may not merge"))
        if refused:
            # The others of a group are asked for again without it.
            log(f"{branch}: {refused}")
            answers += [(key, *reply_text("failed", why)) for key, why in refused]
            continue
        if known.get(branch) in ("opened", "merged") or room <= 0:
            log(f"{branch}: skipped")
            continue
        git("checkout", "-q", "-f", "-B", branch, f"origin/{gitlab.main}")
        try:
            for change in update["changes"]:
                recipe = recipe_of(change["package"])
                text = recipe.read_text(encoding="utf-8")
                text = edit(text, change["old"], change["new"], change["hashes"])
                recipe.write_text(text, encoding="utf-8")
                git("add", "--", str(recipe.relative_to(ROOT)))
        except Problem as e:
            # main moved on since `prepare`: the next run sees it.
            log(f"{branch}: {e}")
            git("checkout", "-q", "-f", f"origin/{gitlab.main}")
            continue
        title = title_of(update)
        git("commit", "-q", "-S", "-m", title)
        # The merge request's own pipeline follows; the branch needs none.
        git("push", "-q", "-f", "-o", "ci.skip", "origin", f"HEAD:refs/heads/{branch}")
        mr = gitlab.call(
            "merge_requests",
            {
                "source_branch": branch,
                "target_branch": gitlab.main,
                "title": title,
                "description": description_of(update, config),
                "labels": LABELS,
                "remove_source_branch": True,
            },
        )
        log(f"opened {mr['web_url']}")
        answers += [(key, *reply_text("open", mr["iid"])) for key in update["keys"]]
        room -= 1
    # As it is now: someone may have ticked another entry meanwhile.
    before = body = gitlab.dashboard()["description"]
    for key, text, untick in answers:
        body = answer(body, key, text, untick)
    if body != before:
        gitlab.call(f"issues/{issue['iid']}", {"description": body}, "PUT")


# ── What the merge request's job builds ──


def needs(text):
    """The packages a recipe names as dependencies."""
    return set(re.findall(r'"zoi:@([a-z0-9+._/-]+)', text))


def plan(recipes, config):
    """Prints `package`, `later` and `dependent` lines: the changed recipes in
    the order they need each other, and what to test with them."""
    changed = {}
    for path in recipes:
        recipe = (ROOT / path).resolve()
        if recipe.is_file() and recipe.is_relative_to(ROOT):
            name = recipe.parent.relative_to(ROOT).as_posix()
            changed[name] = recipe
    wants = {n: needs(r.read_text(encoding="utf-8")) & changed.keys() - {n} for n, r in changed.items()}
    order = []
    while len(order) < len(changed):
        ready = sorted(n for n in changed if n not in order and wants[n] <= set(order))
        # A circle: any one of it first.
        order += ready or [min(n for n in changed if n not in order)]
    limit = len(order) if os.environ.get("BUILD_ALL") == "1" else config["group_builds"]
    for i, name in enumerate(order):
        # Needing one built before it, it can't use a clean sysroot, which
        # only gets published packages.
        how = "with" if wants[name] else "pure"
        print("package" if i < limit else "later", how, changed[name].relative_to(ROOT))
    sizes = {}
    index = ROOT / "index" / "linux-amd64.jsonl"
    if index.is_file():
        for line in index.read_text(encoding="utf-8").split("\n"):
            row = json.loads(line) if line.strip() else {}
            archives = (row.get("archives") or {}).values()
            sizes[row.get("path")] = sum((a or {}).get("size", [0])[0] or 0 for a in archives)
    built = set(order[:limit])
    dependents = []
    for recipe in ROOT.glob("*/**/*.pkg.lua"):
        name = recipe.parent.relative_to(ROOT).as_posix()
        text = recipe.read_text(encoding="utf-8", errors="replace")
        path = recipe.relative_to(ROOT).as_posix()
        if name in changed or not needs(text) & built:
            continue
        if re.search(r"^function test\(", text, re.M) and not re.search(r"\bzpa = false", text):
            # What the index doesn't know yet comes last.
            dependents.append((sizes.get(path, float("inf")), path))
    for _, path in sorted(dependents)[: config["dependents"]]:
        print("dependent with", path)
    if len(dependents) > config["dependents"]:
        print("skipped -", len(dependents) - config["dependents"])


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    commands = parser.add_subparsers(dest="command", required=True)
    command = commands.add_parser("prepare")
    command.add_argument("--output", required=True)
    command.add_argument("--dashboard")
    command.add_argument("--merge-requests")
    for name in ("show", "open"):
        commands.add_parser(name).add_argument("--input", required=True)
    commands.add_parser("plan").add_argument("recipes", nargs="+")
    arguments = parser.parse_args()
    config = load_config()
    if arguments.command == "prepare":
        prepare(arguments, config)
    elif arguments.command == "plan":
        plan(arguments.recipes, config)
    else:
        data = json.loads(Path(arguments.input).read_text(encoding="utf-8"))
        show(data, config) if arguments.command == "show" else open_requests(data, config)


if __name__ == "__main__":
    main()
