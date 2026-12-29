#!/usr/bin/env python3
"""Adds what Zoi 1.44 and later read about older builds to the index.

Usage: older-builds.py OUT_DIR PREVIOUS_INDEX_DIR PLATFORM...
(in the registry's root; called by registry-index.sh, after the index was made)

Writes, for each platform:
- OUT_DIR/<platform>-<digest>.versions.json.zst: every build besides the
  newest whose archives are still published, with the text of its recipe. It
  is uploaded like the file lists, and the index's first line names it
  (`versions`);
- `previous` in the index line of a package whose newest build is not
  (completely) published: its last published build, which Zoi installs
  meanwhile;
- `deltas` in the archives: the deltas that lead to each, so that Zoi can
  apply several in a row.

`zoi registry generate-metadata` of Zoi 1.44 does all of this itself
(--versions-url, --versions-out); registry-index.sh then does not call this
script, and it can go. The format is in docs/specs.mdx of Zoi ("Published
index"); older versions of Zoi ignore all of it.

The builds come from the list before, or without one from the Git history of
the index, and the recipes from the Git history: this needs a full clone. A
request that fails changes nothing: a build stays listed, and a delta is
looked up again in the next run. Only the builds of
packages that GitLab still lists are kept. A recipe that reads files next to it
is left out, as Zoi has only the recipe itself of an older build.

Python's standard library, git and zstd.
"""

import concurrent.futures
import hashlib
import json
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

FORMAT = 1
API = os.environ.get("CI_API_V4_URL", "https://gitlab.com/api/v4")
PROJECT = f"{API}/projects/{os.environ.get('CI_PROJECT_ID', '71125308')}"
PUBLIC = os.environ.get(
    "ZOIDBERG_PACKAGES_API",
    "https://gitlab.com/api/v4/projects/71125308/packages/generic",
)
TOKEN = os.environ.get("CI_JOB_TOKEN", "")
# How long to ask about deltas, for each platform.
SECONDS = float(os.environ.get("ZOI_OLDER_SECONDS", 300))
# The longest chain of deltas listed: Zoi's default max_delta_steps.
MAX_DELTAS = 3
LEVEL = 19


def get(url, tries=4):
    """The content at `url`, None when the server says there is none.

    Raises OSError when it gives no clear answer."""
    for attempt in range(tries):
        request = urllib.request.Request(url)
        if TOKEN and url.startswith(API + "/"):
            request.add_header("JOB-TOKEN", TOKEN)
        try:
            with urllib.request.urlopen(request, timeout=60) as answer:
                return answer.read()
        except urllib.error.HTTPError as error:
            if error.code == 404:
                return None
            wait = error.headers.get("Retry-After", "")
            wait = min(int(wait), 60) if wait.isdigit() else 5 * 2**attempt
        except OSError:
            wait = 5 * 2**attempt
        if attempt + 1 < tries:
            time.sleep(wait)
    raise OSError(f"no answer from {url}")


# ── Versions ──


def full_version(package):
    epoch = package.get("epoch") or 0
    return "{}{}-{}".format(
        f"{epoch}_" if epoch else "",
        package.get("version") or "latest",
        package.get("revision") or "1",
    )


def order(full):
    """A key that sorts full versions as Zoi compares them (vercmp in its
    crates/core/src/version.rs): `~` is older than the end, letters are newer
    than that, numbers newer still."""
    epoch, version, revision = re.fullmatch(
        r"(?:(\d{1,3})_)?(.+)-(\d+)", full
    ).groups()

    def parts(text):
        return [
            (0,) if part == "~" else (3, int(part)) if part.isdigit() else (2, part)
            for part in re.findall(r"~|[0-9]+|[A-Za-z]+", text)
        ] + [(1,)]

    return int(epoch or 0), parts(version), parts(revision)


def shape(full):
    """The channel of a version, as in the pipeline's pruning: the version
    without its epoch, revision and digits."""
    version = re.sub(r"^\d{1,3}_", "", full)
    return re.sub(r"\d", "", re.sub(r"-\d+$", "", version))


def package_id(package):
    repo = package.get("repo") or ""
    name = package["name"]
    return f"{repo.replace('/', '.')}.{name}" if repo else name


def keys_of(package):
    return package.get("sub_packages") or [""]


def builds_for(package, platform):
    allowed = package.get("platforms") or ["all"]
    system = platform.split("-")[0]
    names = {"all", system, platform}
    if system == "macos":
        names.add("darwin")
    return any(
        p.split(":")[1] in names if p.startswith("ci:") else p in names
        for p in allowed
    )


def published(archives):
    return {key: info for key, info in archives.items() if info}


# ── Git ──


def git(*args):
    return subprocess.run(
        ["git", *args], check=True, stdout=subprocess.PIPE
    ).stdout


def blobs(ids):
    """The content of each blob of `ids`, one after the other."""
    with subprocess.Popen(
        ["git", "cat-file", "--batch"],
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
    ) as process:
        for blob in ids:
            process.stdin.write(blob.encode() + b"\n")
            process.stdin.flush()
            header = process.stdout.readline().split()
            if len(header) != 3:
                yield None
                continue
            content = process.stdout.read(int(header[2]))
            process.stdout.read(1)
            yield content
        process.stdin.close()


def versions_of_files(*paths):
    """(path, blob) of each version the files `paths` had, newest first."""
    log = git(
        "log", "--first-parent", "-m", "--format=", "--raw", "--no-renames",
        "--no-abbrev", "-z", "--", *paths,
    )  # fmt: skip
    fields = log.decode("utf-8", "surrogateescape").split("\0")
    seen = set()
    for change, path in zip(fields[::2], fields[1::2]):
        blob = change.split()[3]
        if set(blob) != {"0"} and (path, blob) not in seen:
            seen.add((path, blob))
            yield path, blob


def index_history(platform):
    """The builds that the versions of the index had as the newest, newest
    version of the index first: {path: [build]}, with the digest of the recipe
    as `digest`."""
    found = {}
    seen = set()
    changes = versions_of_files(f"index/{platform}.jsonl")
    for content in blobs(blob for _, blob in changes):
        for line in (content or b"").split(b"\n")[1:]:
            known = hash(line)
            if not line or known in seen:
                continue
            seen.add(known)
            try:
                entry = json.loads(line)
            except ValueError:
                continue
            build = newest_of(entry)
            builds = found.setdefault(entry["path"], [])
            if build and all(b["version"] != build["version"] for b in builds):
                builds.append(build)
    return found


def newest_of(entry):
    archives = published(entry.get("archives") or {})
    if not archives:
        return None
    return {
        "version": full_version(entry["package"]),
        "digest": entry["recipe"],
        "archives": archives,
    }


def recipes(wanted):
    """The texts of the recipes with the digests {path: {digest}} `wanted`."""
    texts = {}
    if not wanted:
        return texts
    # More paths than a command line takes: all of them are looked at.
    paths = list(wanted) if len(wanted) < 500 else ["*.pkg.lua"]
    changes = [c for c in versions_of_files(*paths) if c[0] in wanted]
    left = {path: set(digests) for path, digests in wanted.items()}
    # Lazily: a package whose recipes were found is not read any further.
    asked = []

    def ids():
        for path, blob in changes:
            if left[path]:
                asked.append(path)
                yield blob

    for content in blobs(ids()):
        path = asked[-1]
        digest = "sha512-" + hashlib.sha512(content or b"").hexdigest()
        if digest in left[path]:
            left[path].discard(digest)
            texts[digest] = content.decode("utf-8", "replace")
    return texts


# ── What is published ──


def listed_versions():
    """{package id: {version}} of all that GitLab has; None when it does not
    say."""

    def page(number):
        return json.loads(
            get(
                f"{PROJECT}/packages?package_type=generic&per_page=100"
                f"&order_by=name&sort=asc&page={number}"
            )
            or b"[]"
        )

    found = {}
    first = 1
    try:
        with concurrent.futures.ThreadPoolExecutor(6) as pool:
            while True:
                pages = list(pool.map(page, range(first, first + 6)))
                for package in (p for packages in pages for p in packages):
                    versions = found.setdefault(package["name"], set())
                    versions.add(package["version"])
                if len(pages[-1]) < 100:
                    break
                first += 6
    except (OSError, ValueError) as error:
        print(f"Older builds: GitLab did not list its packages ({error})")
        return None
    return found or None


def delta_size(url, deadline):
    """(size, from) of the delta whose .size is at `url`, None when there is
    none. Raises OSError when that is not known."""
    if time.time() > deadline:
        raise OSError("out of time")
    content = get(url, tries=2)
    if content is None:
        return None
    size = made_from = None
    for line in content.decode("utf-8", "replace").splitlines():
        line = line.strip()
        if line.startswith("from:"):
            made_from = line[5:].strip() or None
        elif size is None and line.removeprefix("down:").strip().isdigit():
            size = int(line.removeprefix("down:").strip())
    return None if size is None else (size, made_from)


def set_deltas(package, platform, builds, deadline):
    """Fills in `deltas` of the archives of `builds`, the newest build first,
    where it is not known yet."""
    for at in reversed(range(len(builds))):
        build, earlier = builds[at], builds[at + 1 :]
        for key, info in build["archives"].items():
            # Without a build before it there is nothing to go on from: Zoi
            # looks for the delta itself.
            if "deltas" in info or not any(key in b["archives"] for b in earlier):
                continue
            name = "{}-{}-{}{}.zdelta.size".format(
                package["name"], build["version"], platform,
                "." + key if key else "",
            )  # fmt: skip
            url = "/".join(
                [PUBLIC]
                + [
                    urllib.parse.quote(part, safe="")
                    for part in (package_id(package), build["version"], name)
                ]
            )
            try:
                delta = delta_size(url, deadline)
            except OSError:
                continue
            if delta is None:
                info["deltas"] = []
                continue
            size, made_from = delta
            if made_from is None:
                # The pipeline makes it from the build before it of the same
                # channel.
                made_from = next(
                    (
                        b["version"]
                        for b in earlier
                        if key in b["archives"]
                        and shape(b["version"]) == shape(build["version"])
                    ),
                    None,
                )
            if made_from is None:
                info["deltas"] = []
                continue
            chain = [
                {"from": made_from, "to": build["version"], "size": size}
            ]
            before = [b for b in earlier if key in b["archives"]]
            if made_from in [b["version"] for b in before[:-1]]:
                base = next(b for b in before if b["version"] == made_from)
                if "deltas" not in base["archives"][key]:
                    continue
                chain += base["archives"][key]["deltas"]
            info["deltas"] = chain[:MAX_DELTAS]


# ── The index ──


def read_index(path):
    """The header and the entries of an index, by path."""
    try:
        with open(path, encoding="utf-8") as file:
            header = json.loads(file.readline())
            entries = [json.loads(line) for line in file if line.strip()]
    except FileNotFoundError:
        return None, []
    return header, entries


def previous_list(header):
    """The builds of the list that `header` names, by path; None when there is
    none to go on from."""
    named = (header or {}).get("versions")
    if not named:
        return None
    try:
        content = get(named["url"])
    except OSError as error:
        print(f"Older builds: {error}; starting from the Git history")
        return None
    if (
        content is None
        or hashlib.sha512(content).hexdigest() != named["sha512"]
    ):
        print("Older builds: the last list is gone, starting from Git history")
        return None
    text = subprocess.run(
        ["zstd", "-dcq"], input=content, check=True, stdout=subprocess.PIPE
    ).stdout
    return {p["path"]: p["builds"] for p in json.loads(text)["packages"]}


def update(platform, out_dir, previous_dir, there):
    index = f"index/{platform}.jsonl"
    header, entries = read_index(index)
    if header is None:
        return
    before_header, before = read_index(f"{previous_dir}/{platform}.jsonl")
    before = {entry["path"]: entry for entry in before}
    known = previous_list(before_header)
    from_history = known is None
    if from_history:
        if there is None:
            # The history also has builds that were removed long ago.
            print(f"Older builds of {platform}: not known, trying next time")
            return
        known = index_history(platform)

    # The builds of each package before its newest, the newest first.
    older = {}
    for entry in entries:
        path, version = entry["path"], full_version(entry["package"])
        last = before.get(path)
        builds = [newest_of(last), last.get("previous")] if last else []
        # One whose recipe is known already comes before the same without.
        texts = {b["version"]: b for b in known.get(path, []) if "recipe" in b}
        candidates = [
            texts.get(b["version"], b) for b in builds + known.get(path, []) if b
        ]
        kept = {}
        published_as = (there or {}).get(package_id(entry["package"]), set())
        for build in candidates:
            if build["version"] in kept or order(build["version"]) >= order(
                version
            ):
                continue
            if there is not None and build["version"] not in published_as:
                continue
            kept[build["version"]] = build
        if kept:
            older[path] = sorted(
                kept.values(), key=lambda b: order(b["version"]), reverse=True
            )

    # What is known about the deltas of the archives, by their hash: the Zoi
    # that made the index does not carry it over.
    deltas = {}
    for entry in before.values():
        for info in published(entry.get("archives") or {}).values():
            if "deltas" in info and "hash" in info:
                deltas[info["name"], info["hash"]] = info["deltas"]
    for entry in entries:
        for info in published(entry.get("archives") or {}).values():
            chain = deltas.get((info["name"], info.get("hash")))
            if chain is not None:
                info["deltas"] = chain

    wanted = {}
    for path, builds in older.items():
        for build in builds:
            if "recipe" not in build:
                wanted.setdefault(path, set()).add(build["digest"])
    texts = recipes(wanted)
    left_out = 0
    packages = []
    work = []
    for entry in entries:
        entry.pop("previous", None)
        package = entry["package"]
        builds = []
        for build in older.get(entry["path"], []):
            text = build.get("recipe") or texts.get(build["digest"])
            if text is None or re.search(r"\b(INCLUDE|IMPORT)\s*\(", text):
                left_out += 1
                continue
            builds.append(
                {
                    "version": build["version"],
                    "recipe": text,
                    "archives": build["archives"],
                }
            )
        newest = {
            "version": full_version(package),
            "archives": published(entry.get("archives") or {}),
        }
        work.append((package, platform, [newest, *builds]))
        if builds:
            packages.append(
                {
                    "path": entry["path"],
                    "name": package["name"],
                    "repo": package.get("repo") or "",
                    "builds": builds,
                }
            )

    deadline = time.time() + SECONDS
    with concurrent.futures.ThreadPoolExecutor(8) as pool:
        for _ in pool.map(lambda item: set_deltas(*item, deadline), work):
            pass

    waiting = 0
    listed = {p["path"]: p["builds"] for p in packages}
    for entry in entries:
        package, archives = entry["package"], entry.get("archives") or {}
        keys = keys_of(package)
        builds = listed.get(entry["path"])
        if not builds or not builds_for(package, platform):
            continue
        if all(archives.get(key) for key in keys):
            continue
        # The last one with as many of the archives as any.
        entry["previous"] = max(
            builds, key=lambda b: sum(key in b["archives"] for key in keys)
        )
        waiting += 1

    header.pop("versions", None)
    if packages:
        text = json.dumps(
            {"format": FORMAT, "platform": platform, "packages": packages},
            ensure_ascii=False,
            separators=(",", ":"),
            sort_keys=True,
        ).encode()
        content = subprocess.run(
            ["zstd", f"-{LEVEL}", "-cq"],
            input=text,
            check=True,
            stdout=subprocess.PIPE,
        ).stdout
        digest = hashlib.sha512(content).hexdigest()
        name = f"{platform}-{digest[:16]}.versions.json.zst"
        with open(f"{out_dir}/{name}", "wb") as file:
            file.write(content)
        header["versions"] = {
            "url": f"{PUBLIC}/zoi-index/{digest[:16]}/{name}",
            "sha512": digest,
            "size": len(content),
        }
        print(
            f"Older builds of {platform}: "
            f"{sum(len(p['builds']) for p in packages)} of {len(packages)} "
            f"packages, {len(content)} bytes ({len(text)} unpacked), "
            f"{left_out} left out, {waiting} in place of an unpublished one"
            + (" (from the Git history)" if from_history else "")
        )
    with open(index + ".new", "w", encoding="utf-8") as file:
        for line in [header, *entries]:
            json.dump(
                line, file, ensure_ascii=False, separators=(",", ":")
            )
            file.write("\n")
    os.replace(index + ".new", index)


def main():
    out_dir, previous_dir, *platforms = sys.argv[1:]
    there = listed_versions()
    for platform in platforms:
        update(platform, out_dir, previous_dir, there)


if __name__ == "__main__":
    main()
