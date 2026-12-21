#!/usr/bin/env python3
"""Composes the registry's AppStream catalog from its published archives.

GNOME Software and KDE Discover show applications (and fonts, codecs,
add-ons...) from AppStream catalog data, not from packages: each component
names the package installing it (<pkgname>), which they install through
PackageKit (zoid on ZoiOS). This script makes that data for every published
archive that ships MetaInfo (usr/share/metainfo, usr/share/appdata), with
`appstreamcli compose` run on the archive's unpacked files (MetaInfo, desktop
entries, icons, fonts, translations), the standard way.

Usage (in the registry's root, run with python3 -I):

  appstream-catalog.py --origin zoidberg --out DIR \
      --url-template 'https://.../zoi-appstream/{digest}/{file}'

Reads index/<platform>.jsonl (archives, their hashes) and the file lists it
names (which archives ship such files), and the previous
appstream/catalog.json. Writes to DIR:

  <origin>-<digest>.xml.gz        the catalog (AppStream catalog XML)
  <origin>-icons-<digest>.tar.gz  its cached icons, <size>/<file>.png
  catalog.json                    the pointer, for appstream/catalog.json

<digest> is the first 16 hex digits of the file's SHA-512; the files are
uploaded at --url-template, which the pointer names with their SHA-512 and
size (Zoi checks both). Nothing is written when there is nothing to compose.

Incremental: the pointer records which archive (by hash) each package's
components came from ("units"); a package whose archive did not change keeps
its components and icons from the previous catalog, which is downloaded
instead of its archive. Everything else is composed again.

The <pkgname> of a component is the name zoid's PackageKit backend uses:
the package name, or name:sub for an archive of a sub-package.
"""

import argparse
import concurrent.futures
import gzip
import hashlib
import io
import json
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import urllib.request
import xml.etree.ElementTree as ET

FORMAT = 1

# What marks an archive as one to compose: AppStream MetaInfo, as installed
# (${usrroot}/usr/share/...). `appstreamcli compose` leaves out desktop
# entries no MetaInfo describes, as AppStream recommends, so an archive with
# only those has nothing to compose.
CANDIDATE_RE = re.compile(
    r"^\$\{usrroot\}/usr/share/(metainfo|appdata)/[^/]+\.(metainfo|appdata)\.xml$"
)

# What a sibling sub-package can contribute to the MetaInfo of another: its
# desktop entries and icons (often split off into another sub-package).
EXTRA_DIRS = ("applications", "icons", "pixmaps")
EXTRA_RE = re.compile(r"^\$\{usrroot\}/usr/share/(applications|icons|pixmaps)/")

# The parts of an archive's /usr/share compose reads: MetaInfo, desktop
# entries, icons, fonts (font components), translations (the languages a
# component lists), MIME types.
SHARE_DIRS = (
    "metainfo",
    "appdata",
    "applications",
    "icons",
    "pixmaps",
    "fonts",
    "locale",
    "mime",
)

SIZE_DIR_RE = re.compile(r"^[0-9]+x[0-9]+(@[0-9]+)?$")
ICON_NAME_RE = re.compile(r"^[A-Za-z0-9_+-][A-Za-z0-9._+-]*\.png$")
XML_LANG = "{http://www.w3.org/XML/1998/namespace}lang"


def log(msg):
    print(msg, flush=True)


def sha512_hex(data):
    return hashlib.sha512(data).hexdigest()


def fetch(url, limit=4 * 1024 * 1024 * 1024):
    """The bytes at url (or a local path)."""
    if not re.match(r"^https?://", url):
        with open(url, "rb") as f:
            return f.read(limit + 1)
    req = urllib.request.Request(url, headers={"User-Agent": "zoidberg-ci"})
    with urllib.request.urlopen(req, timeout=600) as resp:
        return resp.read(limit + 1)


def fetch_to(url, path):
    req = urllib.request.Request(url, headers={"User-Agent": "zoidberg-ci"})
    with urllib.request.urlopen(req, timeout=1800) as resp, open(path, "wb") as f:
        shutil.copyfileobj(resp, f, 1024 * 1024)


def fetch_verified(ref, registry_root):
    """A file a pointer or index header names ({url|path, sha512, size})."""
    loc = ref.get("url") or os.path.join(registry_root, ref.get("path") or "")
    data = fetch(loc)
    if len(data) != ref.get("size") or sha512_hex(data) != ref.get("sha512", "").lower():
        raise ValueError(f"{loc} does not match its digest")
    return data


def digest_matches(path, hexdigest):
    algo = {128: hashlib.sha512, 64: hashlib.sha256}.get(len(hexdigest))
    if algo is None:
        return False
    h = algo()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest() == hexdigest.lower()


def read_index(platform):
    path = os.path.join("index", f"{platform}.jsonl")
    with open(path, encoding="utf-8") as f:
        lines = [l for l in f if l.strip()]
    header = json.loads(lines[0])
    entries = {}
    for line in lines[1:]:
        try:
            e = json.loads(line)
        except ValueError:
            continue
        entries[e["path"]] = e
    return header, entries


def read_file_lists(header):
    ref = header.get("filelists")
    if not ref:
        raise ValueError("the index names no file lists")
    data = fetch_verified(ref, ".")
    out = subprocess.run(
        ["zstd", "-dcq"], input=data, stdout=subprocess.PIPE, check=True
    ).stdout
    return json.loads(out)


def pkgname(name, sub):
    return f"{name}:{sub}" if sub else name


def archive_version(name, archive, platform):
    """The version an archive is published under: its name is
    <name>-<version>-<platform>[.<sub>].zpa."""
    prefix = f"{name}-"
    marker = f"-{platform}"
    if not archive.startswith(prefix) or marker not in archive:
        return None
    return archive[len(prefix) : archive.rindex(marker)]


def archive_url(public, repo, name, archive, platform):
    version = archive_version(name, archive, platform)
    if version is None:
        return None
    pkg_id = (repo.replace("/", ".") + "." if repo else "") + name
    return f"{public}/{pkg_id}/{version}/{archive}"


def candidates(lists, entries):
    """Archives to compose: (unit key, pkgname, archive info, sibling
    archives with desktop entries or icons) for every published archive
    whose files include MetaInfo."""
    out = []
    for pkg in lists.get("packages", []):
        entry = entries.get(pkg.get("path"))
        if not entry:
            continue
        archives = entry.get("archives") or {}
        files = pkg.get("files") or {}
        main_sub = pkg.get("main_sub")
        for sub, paths in sorted(files.items()):
            # A split package's own list is its main sub-package's.
            if sub == "" and main_sub:
                continue
            info = archives.get(sub)
            if not info or not any(CANDIDATE_RE.match(p) for p in paths):
                continue
            siblings = []
            for other, other_paths in sorted(files.items()):
                if other in (sub, "") or not archives.get(other):
                    continue
                if any(EXTRA_RE.match(p) for p in other_paths):
                    siblings.append(archives[other])
            name = pkg["name"]
            out.append(
                {
                    "key": f"{pkg['repo']}/{pkgname(name, sub)}",
                    "pkgname": pkgname(name, sub or None),
                    "repo": pkg["repo"],
                    "name": name,
                    "archive": info,
                    "siblings": siblings,
                }
            )
    return out


def wanted_share_path(dest):
    """The path under the unit tree for an archive destination, when compose
    needs it."""
    if not dest.startswith("${usrroot}/usr/share/"):
        return None
    rel = dest[len("${usrroot}/") :]
    parts = rel.split("/")
    if len(parts) < 4 or parts[2] not in SHARE_DIRS or ".." in parts:
        return None
    return rel


def untar(zpa, dest, members):
    """Extracts members (tar arguments) of archive zpa (a zstd tarball) into
    dest. Member names may or may not start with ./, hence --no-anchored."""
    zstd = subprocess.Popen(["zstd", "-dcq", zpa], stdout=subprocess.PIPE)
    try:
        subprocess.run(
            ["tar", "-x", "-C", dest, "--no-anchored", *members],
            stdin=zstd.stdout,
            check=True,
        )
    finally:
        zstd.stdout.close()
        if zstd.wait() != 0:
            raise ValueError(f"cannot decompress {zpa}")


def unpack(zpa, tree, only_extras=False):
    """Unpacks what compose reads of archive zpa into tree (usr/share/...):
    with only_extras, only desktop entries and icons (of a sibling)."""
    work = tempfile.mkdtemp(dir=os.path.dirname(tree))
    try:
        untar(zpa, work, ["manifest.json"])
        with open(os.path.join(work, "manifest.json"), encoding="utf-8") as f:
            manifest = json.load(f)
        files, links = [], []
        for mapping in (manifest.get("mappings") or {}).values():
            scopes = mapping.get("scopes") or {}
            scope = scopes.get("system") or next(iter(scopes.values()), {})
            for f in scope.get("files") or []:
                rel = wanted_share_path(f.get("dest", ""))
                if rel and (not only_extras or rel.split("/")[2] in EXTRA_DIRS):
                    files.append((rel, f["hash"]))
            for l in scope.get("symlinks") or []:
                rel = wanted_share_path(l.get("link", ""))
                if rel and (not only_extras or rel.split("/")[2] in EXTRA_DIRS):
                    links.append((rel, l.get("target", "")))
        if not files and not links:
            return
        members = sorted({f"pool/{h}" for _, h in files})
        with open(os.path.join(work, "members"), "w", encoding="utf-8") as f:
            f.write("\n".join(members) + "\n")
        if members:
            untar(zpa, work, ["-T", os.path.join(work, "members")])
        for rel, h in files:
            dest = os.path.join(tree, rel)
            os.makedirs(os.path.dirname(dest), exist_ok=True)
            src = os.path.join(work, "pool", h)
            if os.path.isfile(src) and not os.path.lexists(dest):
                shutil.copyfile(src, dest)
        for rel, target in links:
            dest = os.path.join(tree, rel)
            os.makedirs(os.path.dirname(dest), exist_ok=True)
            if target.startswith("${usrroot}/"):
                target = "/" + target[len("${usrroot}/") :]
            if target.startswith("/"):
                # Absolute targets point into the installed system: keep
                # them inside the tree.
                target = os.path.relpath(
                    os.path.join(tree, target.lstrip("/")), os.path.dirname(dest)
                )
            if not os.path.lexists(dest):
                os.symlink(target, dest)
    finally:
        shutil.rmtree(work, ignore_errors=True)


def safe_unit_dir(key):
    return re.sub(r"[^A-Za-z0-9._+-]", "_", key)


def compose_unit(cand, args, work):
    """Downloads, unpacks and composes one archive. Returns (components,
    {size: {file: bytes}}) with <pkgname> set."""
    unit = safe_unit_dir(cand["key"])
    base = os.path.join(work, "units")
    tree = os.path.join(base, unit)
    downloads = os.path.join(work, "downloads", unit)
    os.makedirs(tree, exist_ok=True)
    os.makedirs(downloads, exist_ok=True)
    try:
        for i, info in enumerate([cand["archive"]] + cand["siblings"]):
            url = archive_url(args.public, cand["repo"], cand["name"], info["name"], args.platform)
            if url is None:
                raise ValueError(f"cannot tell the version of {info['name']}")
            zpa = os.path.join(downloads, info["name"])
            fetch_to(url, zpa)
            if info.get("hash") and not digest_matches(zpa, info["hash"]):
                raise ValueError(f"{info['name']} does not match its published hash")
            unpack(zpa, tree, only_extras=i > 0)
            os.remove(zpa)
        out = os.path.join(work, "out", unit)
        os.makedirs(out, exist_ok=True)
        # Run from the units directory with the unit's relative name: compose
        # names some icons (fonts) after the unit's path.
        result = subprocess.run(
            [
                "appstreamcli",
                "compose",
                "--no-net",
                f"--origin={args.origin}",
                "--prefix=/usr",
                f"--data-dir={out}/xml",
                f"--icons-dir={out}/icons",
                f"--hints-dir={out}/hints",
                unit,
            ],
            cwd=base,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
        )
        catalog = os.path.join(out, "xml", f"{args.origin}.xml.gz")
        if not os.path.isfile(catalog):
            # Why, from compose's own report (its hints).
            tail = "\n".join(result.stdout.strip().splitlines()[-15:])
            log(f"  {cand['pkgname']}: compose found nothing:\n{tail}")
            return [], {}
        with gzip.open(catalog, "rb") as f:
            root = ET.fromstring(f.read())
        components = []
        for cpt in root.findall("component"):
            for old in cpt.findall("pkgname"):
                cpt.remove(old)
            ET.SubElement(cpt, "pkgname").text = cand["pkgname"]
            components.append(cpt)
        return components, collect_icons(components, os.path.join(out, "icons"))
    finally:
        shutil.rmtree(tree, ignore_errors=True)
        shutil.rmtree(downloads, ignore_errors=True)


def cached_icons(cpt):
    """(size dir, file) of each cached icon a component names."""
    out = []
    for icon in cpt.findall("icon"):
        if icon.get("type") != "cached" or not icon.text:
            continue
        w, h, scale = icon.get("width"), icon.get("height"), icon.get("scale")
        if not (w and h):
            continue
        size = f"{w}x{h}" + (f"@{scale}" if scale and scale != "1" else "")
        out.append((size, icon.text.strip()))
    return out


def collect_icons(components, icons_dir):
    """The icon files components name, read from icons_dir (<size>/<file>)
    or a dict of the same shape."""
    out = {}
    for cpt in components:
        for size, name in cached_icons(cpt):
            if not SIZE_DIR_RE.match(size) or not ICON_NAME_RE.match(name):
                continue
            if isinstance(icons_dir, dict):
                data = icons_dir.get(size, {}).get(name)
            else:
                path = os.path.join(icons_dir, size, name)
                data = open(path, "rb").read() if os.path.isfile(path) else None
            if data is not None:
                out.setdefault(size, {})[name] = data
    return out


def read_icons_tarball(data):
    out = {}
    with tarfile.open(fileobj=io.BytesIO(data), mode="r:gz") as tar:
        for member in tar.getmembers():
            if not member.isfile():
                continue
            parts = member.name.lstrip("./").split("/")
            if len(parts) != 2 or not SIZE_DIR_RE.match(parts[0]) or not ICON_NAME_RE.match(parts[1]):
                continue
            f = tar.extractfile(member)
            if f is not None:
                out.setdefault(parts[0], {})[parts[1]] = f.read()
    return out


def previous_catalog(path):
    """The previous pointer, its components by pkgname and its icons, when
    they can be read."""
    try:
        with open(path, encoding="utf-8") as f:
            pointer = json.load(f)
        if pointer.get("format") != FORMAT:
            return {}, {}, {}
        catalog = fetch_verified(pointer["catalog"], ".")
        root = ET.fromstring(gzip.decompress(catalog))
        by_pkg = {}
        for cpt in root.findall("component"):
            name = cpt.findtext("pkgname")
            if name:
                by_pkg.setdefault(name, []).append(cpt)
        icons = {}
        if pointer.get("icons"):
            icons = read_icons_tarball(fetch_verified(pointer["icons"], "."))
        return pointer.get("units") or {}, by_pkg, icons
    except FileNotFoundError:
        return {}, {}, {}
    except Exception as e:  # noqa: BLE001 - a broken previous catalog only costs time
        log(f"Not reusing the previous catalog: {e}")
        return {}, {}, {}


def deterministic_gzip(data):
    buf = io.BytesIO()
    with gzip.GzipFile(filename="", mode="wb", fileobj=buf, mtime=0, compresslevel=9) as f:
        f.write(data)
    return buf.getvalue()


def icons_tarball(icons):
    raw = io.BytesIO()
    with tarfile.open(fileobj=raw, mode="w", format=tarfile.GNU_FORMAT) as tar:
        for size in sorted(icons):
            for name in sorted(icons[size]):
                data = icons[size][name]
                info = tarfile.TarInfo(f"{size}/{name}")
                info.size = len(data)
                info.mode = 0o644
                info.mtime = 0
                tar.addfile(info, io.BytesIO(data))
    return deterministic_gzip(raw.getvalue())


def appstreamcli_version():
    try:
        out = subprocess.run(
            ["appstreamcli", "--version"], stdout=subprocess.PIPE, text=True, check=True
        ).stdout
        m = re.search(r"([0-9]+\.[0-9]+[0-9.]*)", out)
        return f"appstreamcli {m.group(1)}" if m else "appstreamcli"
    except (OSError, subprocess.CalledProcessError):
        return "appstreamcli"


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--origin", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--url-template", required=True)
    ap.add_argument("--platform", default="linux-amd64")
    ap.add_argument("--public", default="https://gitlab.com/api/v4/projects/71125308/packages/generic")
    ap.add_argument("--previous", default="appstream/catalog.json")
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--refresh-all", action="store_true", help="compose every archive again")
    args = ap.parse_args()

    header, entries = read_index(args.platform)
    lists = read_file_lists(header)
    cands = candidates(lists, entries)
    log(f"AppStream catalog: {len(cands)} archive(s) with MetaInfo")

    prev_units, prev_components, prev_icons = ({}, {}, {})
    if not args.refresh_all:
        prev_units, prev_components, prev_icons = previous_catalog(args.previous)

    units = {}
    components = []
    icons = {}
    to_compose = []
    for cand in cands:
        digest = (cand["archive"].get("hash") or "").lower()
        if digest and prev_units.get(cand["key"]) == digest:
            reused = prev_components.get(cand["pkgname"], [])
            units[cand["key"]] = digest
            components.extend(reused)
            for size, files in collect_icons(reused, prev_icons).items():
                icons.setdefault(size, {}).update(files)
        else:
            to_compose.append(cand)
    log(f"AppStream catalog: reusing {len(cands) - len(to_compose)}, composing {len(to_compose)}")

    work = tempfile.mkdtemp(prefix="appstream-")
    try:
        with concurrent.futures.ThreadPoolExecutor(max_workers=max(1, args.jobs)) as pool:
            futures = {pool.submit(compose_unit, c, args, work): c for c in to_compose}
            for fut in concurrent.futures.as_completed(futures):
                cand = futures[fut]
                try:
                    found, found_icons = fut.result()
                except Exception as e:  # noqa: BLE001 - one archive never fails the catalog
                    log(f"  {cand['pkgname']}: failed: {e}")
                    continue
                log(f"  {cand['pkgname']}: {len(found)} component(s)")
                units[cand["key"]] = (cand["archive"].get("hash") or "").lower()
                components.extend(found)
                for size, files in found_icons.items():
                    icons.setdefault(size, {}).update(files)
    finally:
        shutil.rmtree(work, ignore_errors=True)

    # One component per id: the same id twice (two packages shipping the
    # same MetaInfo) would make software centers pick either.
    components.sort(key=lambda c: (c.findtext("id") or "", c.findtext("pkgname") or ""))
    seen = {}
    unique = []
    for cpt in components:
        cid = cpt.findtext("id") or ""
        if cid in seen:
            log(f"Warning: {cid} is in both {seen[cid]} and {cpt.findtext('pkgname')}; keeping {seen[cid]}")
            continue
        seen[cid] = cpt.findtext("pkgname")
        unique.append(cpt)

    if not unique:
        log("AppStream catalog: no components, nothing to publish")
        return 0

    root = ET.Element("components", {"version": "1.0", "origin": args.origin})
    root.text = "\n  "
    for i, cpt in enumerate(unique):
        cpt.tail = "\n  " if i < len(unique) - 1 else "\n"
        root.append(cpt)
    xml = b'<?xml version="1.0" encoding="utf-8"?>\n' + ET.tostring(root, encoding="utf-8") + b"\n"
    # Only icons a kept component names.
    used = collect_icons(unique, icons)

    os.makedirs(args.out, exist_ok=True)
    pointer = {
        "format": FORMAT,
        "origin": args.origin,
        "platform": args.platform,
        "generator": appstreamcli_version(),
        "components": len(unique),
    }
    for key, stem, ext, data in (
        ("catalog", args.origin, "xml.gz", deterministic_gzip(xml)),
        ("icons", f"{args.origin}-icons", "tar.gz", icons_tarball(used)),
    ):
        full = sha512_hex(data)
        name = f"{stem}-{full[:16]}.{ext}"
        with open(os.path.join(args.out, name), "wb") as f:
            f.write(data)
        url = args.url_template.replace("{digest}", full[:16]).replace("{file}", name)
        pointer[key] = {"url": url, "sha512": full, "size": len(data)}
    pointer["units"] = dict(sorted(units.items()))
    with open(os.path.join(args.out, "catalog.json"), "w", encoding="utf-8") as f:
        json.dump(pointer, f, indent=1, sort_keys=False)
        f.write("\n")
    log(f"AppStream catalog: {len(unique)} component(s), {sum(len(v) for v in used.values())} icon(s)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
