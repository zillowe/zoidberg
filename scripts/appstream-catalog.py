#!/usr/bin/env python3
"""Composes the registry's AppStream catalog from its published archives.

GNOME Software and KDE Discover show applications (and fonts, codecs,
add-ons...) from AppStream catalog data, not from packages: each component
names the package installing it (<pkgname>), which they install through
PackageKit (zoid on ZoiOS). This script makes that data for every published
archive that ships MetaInfo (usr/share/metainfo, usr/share/appdata) or
desktop entries, with `appstreamcli compose` run on the archive's unpacked
files (MetaInfo, desktop entries, icons, fonts, translations), the standard
way. What compose alone would leave out:

- An application with a desktop entry but no MetaInfo gets MetaInfo from that
  entry and the recipe's metadata() (description, title, long_description,
  website, license, author).
- An icon that is not in the archive (KDE's applications use Breeze's) comes
  from the icon themes' packages (THEMES), else from the recipe's `icon`.
- The recipe's `screenshots` replace the application's own (Zoi's Software
  Center does the same), and its `categories` are used when the application
  names none.
- The ID that upstream or Flathub uses for an application (IDS) is its ID, or
  one it goes by, so that software centers know both for the same.
- Applications whose desktop entry is hidden (NoDisplay) are helpers of
  others, and are left out; so are those that ask for it
  (X-AppStream-Ignore).

At the end it names the applications that still lack something.

Usage (in the registry's root, run with python3 -I):

  appstream-catalog.py --origin zoidberg --out DIR \
      --url-template 'https://.../zoi-appstream/{digest}/{file}'

Reads index/<platform>.jsonl (archives, their hashes) and the file lists it
names (which archives ship such files), and the previous
index/appstream/catalog.json. Writes to DIR:

  <origin>-<digest>.xml.gz        the catalog (AppStream catalog XML)
  <origin>-icons-<digest>.tar.gz  its cached icons, <size>/<file>.png
  catalog.json                    the pointer, for index/appstream/catalog.json

<digest> is the first 16 hex digits of the file's SHA-512; the files are
uploaded at --url-template, which the pointer names with their SHA-512 and
size (Zoi checks both). Nothing is written when there is nothing to compose.

Incremental: the pointer records which archive (by hash) each package's
components came from ("units"), and what of the recipe went into them; a
package for which neither changed keeps its components and icons from the
previous catalog, which is downloaded instead of its archive. Everything else
is composed again.

The <pkgname> of a component is the name zoid's PackageKit backend uses:
the package name, or name:sub for an archive of a sub-package.
"""

import argparse
import concurrent.futures
import fnmatch
import gzip
import hashlib
import io
import json
import os
import re
import shutil
import struct
import subprocess
import sys
import tarfile
import tempfile
import threading
import urllib.request
import xml.etree.ElementTree as ET
import zlib

FORMAT = 1

# Increased when the rules below change what an archive's components are, so
# that every archive is composed again.
RULES = 3

# What marks an archive as one to compose, as installed
# (${usrroot}/usr/share/...): AppStream MetaInfo, or a desktop entry (not
# those of KDE's settings modules, which are never applications).
CANDIDATE_RE = re.compile(
    r"^\$\{usrroot\}/usr/share/("
    r"(metainfo|appdata)/[^/]+\.(metainfo|appdata)\.xml"
    r"|applications/(?!kcm_)[^/]+\.desktop)$"
)
ENTRY_RE = re.compile(r"^\$\{usrroot\}/usr/share/applications/(?!kcm_)[^/]+\.desktop$")

# Component types that are applications.
APP_TYPES = ("desktop-application", "desktop", "console-application", "web-application")

# Desktop entries (patterns) that are shown in menus or open files, but are
# not applications anyone would look for: helpers, demos, developer consoles.
HELPERS = (
    "bssh.desktop",  # Avahi's lists of SSH and VNC servers
    "bvnc.desktop",
    "cups.desktop",  # opens the printing server's web page
    "fcitx5-configtool.desktop",  # starts the one of the desktop's package
    "geoclue-where-am-i.desktop",
    "jconsole-java*-openjdk.desktop",
    "jshell-java*-openjdk.desktop",
    "org.fcitx.fcitx5-migrator.desktop",
    "org.gnome.Mutter.Mdk.desktop",
    "org.gnome.RestDemo.desktop",
    "org.gnome.Vte.App.Gtk*.desktop",
    "org.gtk.Demo4.desktop",
    "org.gtk.PrintEditor4.desktop",
    "org.gtk.WidgetFactory4.desktop",
    "org.gtk.gtk4.NodeEditor.desktop",
    "org.kde.plasma.bigscreen.uvcviewer.desktop",
    "org.kde.plasma.emojier.desktop",  # part of Plasma, which is not one
    "org.zillowe.ZoiosInstaller.desktop",  # for the installation media
    "plasma-bigscreen-swap-session.desktop",  # starts another session
    "stoken-gui-small.desktop",
    "vkcube.desktop",
    "vkcubepp.desktop",
    "xgpsspeed.desktop",
)

# The applications of archives with several desktop entries, no MetaInfo and
# none named like the package, and those that MetaInfo in the archive leaves
# out. These are shown even when menus hide them.
APPLICATIONS = {
    "fcitx5-configtool:main": ["org.fcitx.fcitx5-config-qt.desktop"],
    "grantlee-editor": [
        "org.kde.headerthemeeditor.desktop",
        "org.kde.contactthemeeditor.desktop",
        "org.kde.contactprintthemeeditor.desktop",
    ],
    "libreoffice:main": [
        "libreoffice-startcenter.desktop",  # stands for all of LibreOffice
        "libreoffice-math.desktop",
    ],
    "mbox-importer": ["org.kde.mboximporter.desktop"],
    "mupdf:gl": ["mupdf-gl.desktop"],
    "mupdf:viewer": ["mupdf.desktop"],
    "v4l-utils:qt": ["qv4l2.desktop", "qvidcap.desktop"],
}

# The IDs that applications have upstream or on Flathub, where the archive's
# are others: {<pkgname>: {desktop entry or component ID: ID}}. MetaInfo made
# here gets it as its ID, and the archive's own MetaInfo as one more that the
# application goes by (<provides><id>). Zoi's Software Center shows a package
# and a Flatpak with the same ID as one, so only add what is the same program;
# capitals and a ".desktop" at the end make no difference.
IDS = {
    "fluxer": {"app.fluxer.FluxerDesktop.desktop": "app.fluxer.Fluxer"},
    "gvim": {"gvim.desktop": "org.vim.Vim"},
    "libreoffice:main": {
        "libreoffice-startcenter.desktop": "org.libreoffice.LibreOffice",
    },
    "opentabletdriver": {
        "opentabletdriver.desktop": "net.opentabletdriver.OpenTabletDriver",
    },
    "proton-vpn-gtk-app": {"proton.vpn.app.gtk.desktop": "com.protonvpn.www"},
    "vscodium": {"codium.desktop": "com.vscodium.codium"},
}

# Descriptions, as Markdown, of applications the recipe's `long_description`
# does not reach, as that is about the package: {<pkgname>: {component ID:
# text}}.
DESCRIPTIONS = {
    "grantlee-editor": {
        "org.kde.contactprintthemeeditor.desktop": (
            "Changes how KAddressBook prints contacts. A theme is written in HTML, with placeholders for the name, addresses and other details of a contact.\n\n"
            "The editor shows a preview with an example contact, and can install the theme or pack it to share it."
        ),
        "org.kde.contactthemeeditor.desktop": (
            "Changes how KAddressBook shows contacts and groups. A theme is written in HTML, with placeholders for the name, addresses and other details of a contact.\n\n"
            "The editor shows a preview with an example contact, and can install the theme or pack it to share it."
        ),
        "org.kde.headerthemeeditor.desktop": (
            "Changes how KMail shows the header of messages: the subject, sender, recipients and date. A theme is written in HTML, with placeholders for these.\n\n"
            "The editor shows a preview with an example message, and can install the theme or pack it to share it."
        ),
    },
    "kosmindoormap:main": {
        "org.kde.kosmindoormap.desktop": (
            "Shows the map of the inside of large buildings, such as railway stations and airports, one floor at a time, with data of OpenStreetMap.\n\n"
            "It demonstrates the library KOSMIndoorMap, which other KDE applications show such maps with."
        ),
    },
    "libreoffice:main": {
        "libreoffice-math.desktop": (
            "Math writes formulas, for documents of the other LibreOffice programs or on their own.\n\n"
            "- Formulas are put together from a list of elements or typed as text\n"
            "- The formula is shown while it is written\n"
            "- Formulas can be read from and saved as MathML"
        ),
    },
    "marble:maps": {
        "org.kde.marble.maps.desktop": (
            "Shows a map of the world with data of OpenStreetMap.\n\n"
            "- Searches for places and addresses\n"
            "- Finds routes by car, by bicycle and on foot\n"
            "- Shows the way step by step while travelling, on a device that knows its position"
        ),
    },
    "marble:qt": {
        "org.kde.marble-qt.desktop": (
            "Marble is a globe and an atlas. It shows the Earth, the Moon and other planets, as a globe or as a flat map.\n\n"
            "- Has different maps, among them satellite pictures and OpenStreetMap\n"
            "- Searches for places, measures distances and finds routes\n"
            "- Shows day and night, clouds and other layers\n\n"
            "This variant uses only Qt, without the libraries of KDE."
        ),
    },
    "mupdf:gl": {
        "mupdf-gl.desktop": (
            "MuPDF opens PDF, XPS and EPUB files and comics quickly, in a window that shows nothing but the page. It is used with the keyboard and the mouse.\n\n"
            "- Searches, follows links and shows the table of contents\n"
            "- Adds notes to PDF files and fills in forms\n"
            "- Draws with OpenGL"
        ),
    },
    "mupdf:viewer": {
        "mupdf.desktop": (
            "MuPDF opens PDF, XPS and EPUB files and comics quickly, in a window that shows nothing but the page. It is used with the keyboard and the mouse.\n\n"
            "This is the simpler of its two viewers. The other one, MuPDF with OpenGL, also shows the table of contents and adds notes to PDF files."
        ),
    },
    "v4l-utils:qt": {
        "qv4l2.desktop": (
            "Shows and changes the settings of webcams, TV cards and other video devices, and shows their picture.\n\n"
            "- Lists every control that the driver of the device has\n"
            "- Chooses the input, format, size and frame rate\n"
            "- Shows the picture and can save it to a file"
        ),
        "qvidcap.desktop": (
            "Shows the picture of a webcam or another video device, in a window with as little as possible around it.\n\n"
            "It can also show a file with raw video, and test patterns, for those who work on drivers."
        ),
    },
}

# Screenshots of applications the recipe's own `screenshots` do not reach, as
# they are for one application: {<pkgname>: {component id: [(url, caption)]}}.
SCREENSHOTS = {
    "cockpit:main": {
        "org.cockpit_project.cockpit": [
            (
                "https://raw.githubusercontent.com/cockpit-project/cockpit/375/doc/overview-light.png",
                "The state of the server",
            ),
            (
                "https://raw.githubusercontent.com/cockpit-project/cockpit/375/doc/networking-light.png",
                "Network interfaces and the firewall",
            ),
        ],
    },
    "libreoffice:main": {
        "libreoffice-math.desktop": [
            ("https://hub.libreoffice.org/screenshots/math-01.png", "Writing a formula"),
            ("https://hub.libreoffice.org/screenshots/math-02.png", "The elements of formulas"),
        ],
    },
    "marble:qt": {
        "org.kde.marble-qt.desktop": [
            (
                "https://marble.kde.org/img/gallery/marble-windows-osm-routing.png",
                "A route on OpenStreetMap",
            ),
            (
                "https://marble.kde.org/img/gallery/marble-desktop-atlas-osx.png",
                "The atlas and its legend",
            ),
        ],
    },
    "network-manager-applet:connection-editor": {
        "nm-connection-editor.desktop": [
            (
                "https://gitlab.gnome.org/GNOME/network-manager-applet/-/raw/1.36.0/nm-connection-editor.png",
                "The addresses of a connection",
            ),
        ],
    },
    "tools:main": {
        "io.qt.Linguist": [
            (
                "https://raw.githubusercontent.com/qt/qttools/v6.12.1/src/linguist/linguist/doc/images/linguist-linguist_2.webp",
                "Translating the texts of an application",
            ),
        ],
        "io.qt.qdbusviewer": [
            (
                "https://raw.githubusercontent.com/flathub/io.qt.qdbusviewer/2c88e30cc63b59349c4700fc2de606f1b8402131/Screenshots/MainWindow.png",
                "The services on the session bus",
            ),
        ],
    },
}

# Packages with the icon themes that applications take icons from, as
# <repo>/<name>. KDE's applications look in the first one first.
THEMES = ("main/kde/breeze-icons", "main/gnome/adwaita-icon-theme")

# The registry's categories (PACKAGE_CATEGORIES in Zoi) as AppStream's.
CATEGORIES = {
    "create": "Graphics",
    "media": "AudioVideo",
    "develop": "Development",
    "internet": "Network",
    "office": "Office",
    "games": "Game",
    "education": "Education",
    "system": "System",
    "utilities": "Utility",
}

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
    whose files include MetaInfo or a desktop entry."""
    out = []
    for pkg in lists.get("packages", []):
        entry = entries.get(pkg.get("path"))
        if not entry:
            continue
        archives = entry.get("archives") or {}
        files = pkg.get("files") or {}
        main_sub = pkg.get("main_sub")
        package = entry.get("package") or {}
        mains = {"", main_sub, *(package.get("main_subs") or [])}
        # What the recipe says is about the package as a whole: its main
        # part, or the only part with applications when that has none.
        with_entries = {
            s for s, paths in files.items() if any(ENTRY_RE.match(p) for p in paths)
        }
        if with_entries & mains:
            presented = mains
        else:
            presented = with_entries if len(with_entries) == 1 else set()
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
                    "package": package,
                    "presented": sub in presented,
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


def link_target(rel, target):
    """The path in the tree a symbolic link at rel points to."""
    if target.startswith("${usrroot}/"):
        target = target[len("${usrroot}") :]
    if target.startswith("/"):
        return os.path.normpath(target.lstrip("/"))
    return os.path.normpath(os.path.join(os.path.dirname(rel), target))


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
        files, links, others = [], [], {}
        for mapping in (manifest.get("mappings") or {}).values():
            scopes = mapping.get("scopes") or {}
            scope = scopes.get("system") or next(iter(scopes.values()), {})
            for f in scope.get("files") or []:
                rel = wanted_share_path(f.get("dest", ""))
                if rel and (not only_extras or rel.split("/")[2] in EXTRA_DIRS):
                    files.append((rel, f["hash"]))
                elif not rel:
                    others[f.get("dest", "").removeprefix("${usrroot}/")] = f["hash"]
            for l in scope.get("symlinks") or []:
                rel = wanted_share_path(l.get("link", ""))
                if rel and (not only_extras or rel.split("/")[2] in EXTRA_DIRS):
                    links.append((rel, l.get("target", "")))
        if not files and not links:
            return

        def copy(files):
            """Copies (path in the tree, hash) of the archive's files."""
            if not files:
                return
            with open(os.path.join(work, "members"), "w", encoding="utf-8") as f:
                f.write("\n".join(sorted({f"pool/{h}" for _, h in files})) + "\n")
            untar(zpa, work, ["-T", os.path.join(work, "members")])
            for rel, h in files:
                dest = os.path.join(tree, rel)
                os.makedirs(os.path.dirname(dest), exist_ok=True)
                src = os.path.join(work, "pool", h)
                if os.path.isfile(src) and not os.path.lexists(dest):
                    shutil.copyfile(src, dest)

        # Links to files outside of what is unpacked (LibreOffice's desktop
        # entries) become those files.
        outside = {rel: others.get(link_target(rel, target)) for rel, target in links}
        copy(files + [(rel, h) for rel, h in outside.items() if h])
        # An icon a desktop entry names by its path can be anywhere.
        named = {keys.get("Icon", "").lstrip("/") for keys in read_entries(tree).values()}
        copy(
            [
                (f"usr/share/pixmaps/{os.path.basename(path)}", others[path])
                for path in sorted(named & others.keys())
            ]
        )
        for rel, target in links:
            dest = os.path.join(tree, rel)
            os.makedirs(os.path.dirname(dest), exist_ok=True)
            # Absolute targets point into the installed system: keep them
            # inside the tree.
            target = os.path.relpath(
                os.path.join(tree, link_target(rel, target)), os.path.dirname(dest)
            )
            if not os.path.lexists(dest):
                os.symlink(target, dest)
    finally:
        shutil.rmtree(work, ignore_errors=True)


def unit_state(cand, themes):
    """What a unit's components are made from: the archive's hash, and a
    digest of these rules, which icon themes there are and what the recipe
    says."""
    package = cand["package"]
    said = [
        RULES,
        sorted(themes.sources),
        cand["presented"],
        SCREENSHOTS.get(cand["pkgname"]),
    ]
    # Only where there are any, so that the others are not composed again.
    said += [
        table[cand["pkgname"]]
        for table in (APPLICATIONS, IDS, DESCRIPTIONS)
        if cand["pkgname"] in table
    ]
    said += [
        package.get(field)
        for field in (
            "description",
            "title",
            "long_description",
            "icon",
            "screenshots",
            "categories",
            "website",
            "license",
            "author",
            "bins",
            "sub_bins",
        )
    ]
    digest = (cand["archive"].get("hash") or "").lower()
    return digest and f"{digest}+{sha512_hex(json.dumps(said, sort_keys=True).encode())[:16]}"


def read_entry(path):
    """The [Desktop Entry] keys of a desktop entry, translations left out."""
    keys = {}
    section = None
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            line = line.strip()
            if line.startswith("["):
                section = line
            elif section == "[Desktop Entry]" and "=" in line and not line.startswith("#"):
                key, value = line.split("=", 1)
                keys.setdefault(key.strip(), value.strip())
    return keys


def is_shown(name, keys):
    """Whether a desktop entry is an application's in menus."""
    return (
        not any(fnmatch.fnmatchcase(name, helper) for helper in HELPERS)
        and keys.get("Type", "Application") == "Application"
        and keys.get("NoDisplay", "").lower() != "true"
        and keys.get("Hidden", "").lower() != "true"
        and keys.get("X-AppStream-Ignore", "").lower() != "true"
    )


def read_entries(tree):
    """The desktop entries in a unit's tree, by file name."""
    base = os.path.join(tree, "usr/share/applications")
    out = {}
    for name in sorted(os.listdir(base)) if os.path.isdir(base) else []:
        path = os.path.join(base, name)
        if name.endswith(".desktop") and os.path.isfile(path):
            out[name] = read_entry(path)
    return out


def read_metainfo(tree):
    """The components of the MetaInfo files in a unit's tree."""
    out = []
    for directory in ("metainfo", "appdata"):
        base = os.path.join(tree, "usr/share", directory)
        for name in sorted(os.listdir(base)) if os.path.isdir(base) else []:
            if not name.endswith((".metainfo.xml", ".appdata.xml")):
                continue
            try:
                root = ET.parse(os.path.join(base, name)).getroot()
            except (ET.ParseError, OSError):
                continue
            if root.tag == "component":
                out.append(root)
    return out


def named_like(name, keys, cand):
    """Whether a desktop entry (or component) is named like its package."""
    wanted = {cand["name"].lower(), cand["pkgname"].rsplit(":", 1)[-1].lower()}
    last = name.removesuffix(".desktop").rsplit(".", 1)[-1].lower()
    return last in wanted or keys.get("Name", "").lower() in wanted


def applications(entries, cand):
    """The desktop entries that are the applications of an archive without
    MetaInfo for any, and those it cannot choose from."""
    shown = {n: k for n, k in entries.items() if is_shown(n, k)}
    chosen = [n for n in APPLICATIONS.get(cand["pkgname"], []) if n in entries]
    if chosen or len(shown) < 2:
        return chosen or list(shown), []
    like = [n for n, k in shown.items() if named_like(n, k, cand)]
    return (like[:1], []) if like else ([], list(shown))


def add_text(parent, tag, text, **attributes):
    node = ET.SubElement(parent, tag, attributes)
    node.text = text
    return node


def add_description(parent, markdown):
    """Adds a <description> with the paragraphs and lists of Markdown."""
    description = ET.SubElement(parent, "description")
    plain = lambda s: re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", re.sub(r"\*\*|`", "", s)).strip()
    for block in re.split(r"\n\s*\n", markdown.strip()):
        words, items = [], []
        for line in block.splitlines():
            line = line.strip()
            if re.match(r"[-*] ", line):
                items.append(line[2:])
            elif items:
                items[-1] += " " + line
            else:
                words.append(line.lstrip("# "))
        if words:
            add_text(description, "p", plain(" ".join(words)))
        if items:
            ul = ET.SubElement(description, "ul")
            for item in items:
                add_text(ul, "li", plain(item))


def write_metainfo(tree, name, keys, cand, alone):
    """Writes MetaInfo for an application with only a desktop entry. The
    recipe describes it when it is `alone` in what the recipe is about, or
    has the title of it."""
    package = cand["package"]
    alone = alone or keys.get("Name") == package.get("title")
    said = package if alone and cand["presented"] else {}
    terminal = keys.get("Terminal", "").lower() == "true"
    root = ET.Element(
        "component", {"type": "console-application" if terminal else "desktop-application"}
    )
    known_id = IDS.get(cand["pkgname"], {}).get(name)
    add_text(root, "id", known_id or name)
    add_text(root, "metadata_license", "CC0-1.0")
    if package.get("license"):
        add_text(root, "project_license", package["license"])
    title = said.get("title") or keys.get("Name") or cand["name"]
    add_text(root, "name", title)
    summary = keys.get("Comment") or keys.get("GenericName") or ""
    if not summary or summary.lower() == title.lower() or len(summary) > 100:
        summary = package.get("description") or title
    summary = summary.strip().rstrip(".")
    add_text(root, "summary", summary[:1].upper() + summary[1:])
    add_description(root, said.get("long_description") or package.get("description") or summary)
    author = (package.get("author") or {}).get("name")
    if author:
        host = re.match(r"https?://(?:www\.)?([\w.-]+)", package["author"].get("website") or "")
        name_of = ".".join(reversed(host.group(1).lower().split("."))) if host else "org.zillowe.unknown"
        developer = ET.SubElement(root, "developer", {"id": name_of})
        add_text(developer, "name", author)
    if (package.get("website") or "").startswith("http"):
        add_text(root, "url", package["website"], type="homepage")
    add_text(root, "launchable", name, type="desktop-id")
    if known_id:
        add_text(ET.SubElement(root, "provides"), "id", name)
    if terminal:
        # compose reads these from the desktop entry of graphical ones only.
        if keys.get("Icon"):
            add_text(root, "icon", keys["Icon"], type="stock")
        known = [c for c in keys.get("Categories", "").split(";") if c and c != "ConsoleOnly"]
        if known:
            categories = ET.SubElement(root, "categories")
            for category in known:
                add_text(categories, "category", category)
        program = os.path.basename((keys.get("Exec") or "").split(" ")[0].strip('"'))
        if program:
            provides = root.find("provides")
            if provides is None:
                provides = ET.SubElement(root, "provides")
            add_text(provides, "binary", program)
    base = os.path.join(tree, "usr/share/metainfo")
    os.makedirs(base, exist_ok=True)
    ET.ElementTree(root).write(
        os.path.join(base, name.removesuffix(".desktop") + ".metainfo.xml"),
        encoding="utf-8",
        xml_declaration=True,
    )


class Themes:
    """The icons of the THEMES packages, downloaded when first needed."""

    def __init__(self, lists, entries, args, work):
        self.args, self.work = args, os.path.join(work, "themes")
        self.lock = threading.Lock()
        self.icons = {}
        self.sources = {}
        self.failed = False
        for pkg in lists.get("packages", []):
            key = f"{pkg['repo']}/{pkg['name']}"
            entry = entries.get(pkg.get("path"))
            if key in THEMES and entry:
                archives = entry.get("archives") or {}
                info = archives.get(pkg.get("main_sub") or "") or archives.get("")
                if info:
                    self.sources[key] = (pkg["repo"], pkg["name"], info)

    def load(self, key):
        """Icon name -> file, for one theme."""
        with self.lock:
            if key in self.icons:
                return self.icons[key]
            found = {}
            self.icons[key] = found
            if key not in self.sources:
                return found
            try:
                repo, name, info = self.sources[key]
                tree = os.path.join(self.work, safe_unit_dir(key), "tree")
                os.makedirs(tree, exist_ok=True)
                zpa = os.path.join(os.path.dirname(tree), info["name"])
                fetch_archive(self.args, repo, name, info, zpa)
                unpack(zpa, tree, only_extras=True)
                os.remove(zpa)
                found.update(icon_files(tree))
            except Exception as e:  # noqa: BLE001 - only the icons are missing then
                log(f"Warning: no icons from {key}: {e}")
                self.failed = True
            return found

    def find(self, icon, repo):
        order = THEMES if repo.startswith("main/kde") else sorted(
            THEMES, key=lambda key: "breeze" in key and not repo.startswith("main/kde")
        )
        for key in order:
            path = self.load(key).get(icon)
            if path:
                return path
        return None


def icon_files(tree):
    """The best file for each icon name in a tree: an application's, not
    symbolic, scalable or else the largest."""
    best = {}
    for base in ("usr/share/icons", "usr/share/pixmaps"):
        for directory, _, names in os.walk(os.path.join(tree, base)):
            parts = directory.split("/")
            if any("dark" in part for part in parts):
                continue
            sizes = [int(m.group(1)) for m in (re.match(r"([0-9]+)(x[0-9]+)?$", p) for p in parts) if m]
            for file in names:
                stem, ext = os.path.splitext(file)
                path = os.path.join(directory, file)
                if ext not in (".svg", ".png", ".xpm") or not os.path.isfile(path):
                    continue
                size = 1024 if "scalable" in parts else max(sizes, default=0)
                rank = ("apps" in parts, [".xpm", ".png", ".svg"].index(ext), size)
                if stem not in best or rank > best[stem][0]:
                    best[stem] = (rank, path)
    return {stem: path for stem, (_, path) in best.items()}


def png_of_xpm(data):
    """An XPM picture, which compose does not read, as PNG."""
    lines = re.findall(r'"([^"]*)"', data.decode("latin-1"))
    width, height, colors, chars = (int(n) for n in lines[0].split()[:4])
    named = {"none": "00000000", "black": "000000ff", "white": "ffffffff"}
    palette = {}
    for line in lines[1 : colors + 1]:
        color = re.search(r"\bc\s+(\S+)", line[chars:]).group(1).lower()
        if color.startswith("#"):
            digits = (len(color) - 1) // 3
            parts = [color[1 + i * digits :][:digits] for i in range(3)]
            rgba = "".join((part * 2)[:2] for part in parts) + "ff"
        else:
            rgba = named[color]
        palette[line[:chars]] = bytes.fromhex(rgba)
    rows = b""
    for line in lines[colors + 1 : colors + 1 + height]:
        rows += b"\0" + b"".join(palette[line[x * chars :][:chars]] for x in range(width))
    out = b"\x89PNG\r\n\x1a\n"
    for kind, body in (
        (b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)),
        (b"IDAT", zlib.compress(rows)),
        (b"IEND", b""),
    ):
        out += struct.pack(">I", len(body)) + kind + body
        out += struct.pack(">I", zlib.crc32(kind + body))
    return out


def is_installed_icon(tree, icon):
    """Whether compose finds an icon by itself: an application's in hicolor,
    64 pixels wide or more."""
    hicolor = os.path.join(tree, "usr/share/icons/hicolor")
    for size in os.listdir(hicolor) if os.path.isdir(hicolor) else []:
        pixels = re.match(r"[0-9]+", size)
        if size != "scalable" and not (pixels and int(pixels.group()) >= 64):
            continue
        for ext in ("svg", "png"):
            if os.path.isfile(os.path.join(hicolor, size, "apps", f"{icon}.{ext}")):
                return True
    return False


def provide_icon(tree, icon, cand, themes):
    """Puts an icon an application names where compose looks for it."""
    icon = re.sub(r"\.(png|svg|xpm)$", "", os.path.basename(icon))
    if not icon or is_installed_icon(tree, icon):
        return
    # The archive's own is better than a theme's, unless it is a small one.
    own = icon_files(tree).get(icon)
    path = own if own and own.endswith(".svg") else themes.find(icon, cand["repo"]) or own
    url = cand["package"].get("icon") or ""
    if path:
        with open(path, "rb") as f:
            data = f.read()
        if path.endswith(".xpm"):
            data = png_of_xpm(data)
    elif url.startswith("https://") and cand["presented"]:
        data = fetch(url, 4 * 1024 * 1024)
    else:
        # Not kept as composed when the next run may find it.
        if themes.failed:
            raise ValueError(f"its icon {icon} is not in the archive, and a theme is missing")
        return
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        # The size is in the header. compose takes the directory's word, and
        # nothing below 64 pixels, so smaller ones are enlarged to that.
        width = int.from_bytes(data[16:20], "big")
        size = next((s for s in (512, 256, 128) if s <= width), 64)
        size, ext = f"{size}x{size}", "png"
    elif b"<svg" in data[:4096]:
        size, ext = "scalable", "svg"
    else:
        return
    dest = os.path.join(tree, "usr/share/icons/hicolor", size, "apps")
    os.makedirs(dest, exist_ok=True)
    with open(os.path.join(dest, f"{icon}.{ext}"), "wb") as f:
        f.write(data)


def tidy(tree):
    """Corrects what compose does not accept: a launchable named twice (the
    second one is missing then), icons named by their path."""
    for directory in ("metainfo", "appdata"):
        base = os.path.join(tree, "usr/share", directory)
        for name in sorted(os.listdir(base)) if os.path.isdir(base) else []:
            path = os.path.join(base, name)
            try:
                root = ET.parse(path).getroot()
            except (ET.ParseError, OSError):
                continue
            seen, twice = set(), []
            for node in root.findall("launchable"):
                key = (node.get("type"), (node.text or "").strip())
                if key in seen:
                    twice.append(node)
                seen.add(key)
            for node in twice:
                root.remove(node)
            if twice:
                ET.ElementTree(root).write(path, encoding="utf-8", xml_declaration=True)
    for name, keys in read_entries(tree).items():
        icon = keys.get("Icon", "")
        if not icon.startswith("/"):
            continue
        path = os.path.join(tree, "usr/share/applications", name)
        with open(path, encoding="utf-8", errors="replace") as f:
            text = f.read()
        stem = re.sub(r"\.(png|svg|xpm)$", "", os.path.basename(icon))
        text = re.sub(r"(?m)^Icon\s*=\s*" + re.escape(icon) + r"\s*$", f"Icon={stem}", text)
        with open(path, "w", encoding="utf-8") as f:
            f.write(text)


def prepare(tree, cand, themes, own):
    """Completes a unit's tree for compose. Returns its desktop entries; `own`
    names those that are not a sibling's."""
    tidy(tree)
    entries = read_entries(tree)
    known = [c for c in read_metainfo(tree) if c.get("type") in APP_TYPES]
    icons = set()
    for cpt in known:
        launch = [(n.text or "").strip() for n in cpt.findall("launchable")]
        launch.append((cpt.findtext("id") or "").strip().removesuffix(".desktop") + ".desktop")
        icons |= {entries[n].get("Icon", "") for n in launch if n in entries}
        icons |= {(n.text or "").strip() for n in cpt.findall("icon") if n.get("type") == "stock"}
    named = {n for cpt in known for n in launchables(cpt)}
    if known:
        for name in APPLICATIONS.get(cand["pkgname"], []):
            if name in entries and name in own and name not in named:
                write_metainfo(tree, name, entries[name], cand, False)
                icons.add(entries[name].get("Icon", ""))
    else:
        chosen, unclear = applications({n: k for n, k in entries.items() if n in own}, cand)
        if unclear:
            log(f"Warning: {cand['pkgname']}: which of {', '.join(unclear)} is its application? See APPLICATIONS.")
        for name in chosen:
            write_metainfo(tree, name, entries[name], cand, len(chosen) == 1)
            icons.add(entries[name].get("Icon", ""))
    for icon in sorted(icons - {""}):
        provide_icon(tree, icon, cand, themes)
    return entries


def own_text(cpt, tag):
    """A component's text for a tag that is not a translation."""
    lang = "{http://www.w3.org/XML/1998/namespace}lang"
    return next((n.text or "" for n in cpt.findall(tag) if not n.get(lang)), "")


def launchables(cpt):
    return [(n.text or "").strip() for n in cpt.findall("launchable") if n.get("type") == "desktop-id"]


def is_helper(cpt, entries, cand):
    """Whether every desktop entry of a component is one menus do not show."""
    names = [n for n in launchables(cpt) if n in entries]
    if set(names) & set(APPLICATIONS.get(cand["pkgname"], [])):
        return False
    return (
        cpt.get("type") in APP_TYPES
        and bool(names)
        and not any(is_shown(n, entries[n]) for n in names)
    )


def set_screenshots(cpt, shots):
    """Replaces a component's screenshots by (url, caption) ones."""
    for old in cpt.findall("screenshots"):
        cpt.remove(old)
    node = ET.SubElement(cpt, "screenshots")
    for i, (url, caption) in enumerate(shots):
        one = ET.SubElement(node, "screenshot", {"type": "default"} if i == 0 else {})
        if caption:
            add_text(one, "caption", caption)
        add_text(one, "image", url, type="source")


def add_id(cpt, other):
    """Adds an ID that a component goes by besides its own."""
    provides = cpt.find("provides")
    if provides is None:
        provides = ET.SubElement(cpt, "provides")
    if other not in [cpt.findtext("id"), *(n.text for n in provides.findall("id"))]:
        add_text(provides, "id", other)


def present(components, cand):
    """Adds the recipe's screenshots and categories to the application the
    recipe is about, and IDS, DESCRIPTIONS and SCREENSHOTS to the others."""
    apps = [c for c in components if c.get("type") in APP_TYPES]
    for cpt in apps:
        other = IDS.get(cand["pkgname"], {}).get(cpt.findtext("id"))
        if other:
            add_id(cpt, other)
        text = DESCRIPTIONS.get(cand["pkgname"], {}).get(cpt.findtext("id"))
        if text:
            for old in cpt.findall("description"):
                cpt.remove(old)
            add_description(cpt, text)
        shots = SCREENSHOTS.get(cand["pkgname"], {}).get(cpt.findtext("id"))
        if shots:
            set_screenshots(cpt, shots)
    like = [
        c
        for c in apps
        if any(named_like(n, {"Name": own_text(c, "name")}, cand) for n in launchables(c) or [""])
    ]
    package = cand["package"]
    if not cand["presented"] or not (like or len(apps) == 1):
        return
    cpt = (like or apps)[0]
    shots = [
        (s["url"], s.get("caption"))
        for s in package.get("screenshots") or []
        if s.get("url", "").startswith("https://")
    ]
    if shots:
        set_screenshots(cpt, shots)
    mapped = [CATEGORIES[c] for c in package.get("categories") or [] if c in CATEGORIES]
    if mapped and cpt.find("categories/category") is None:
        for old in cpt.findall("categories"):
            cpt.remove(old)
        node = ET.SubElement(cpt, "categories")
        for category in mapped:
            add_text(node, "category", category)


def lacking(cpt):
    """What a software center would miss of an application."""
    checks = {
        "icon": cpt.find("icon") is not None,
        "summary": bool(cpt.findtext("summary")),
        "description": cpt.find("description") is not None,
        "category": cpt.find("categories/category") is not None,
        "screenshot": cpt.find("screenshots/screenshot/image") is not None,
    }
    return [what for what, there in checks.items() if not there]


def safe_unit_dir(key):
    return re.sub(r"[^A-Za-z0-9._+-]", "_", key)


def fetch_archive(args, repo, name, info, path):
    """Downloads a published archive to path, and checks its hash."""
    url = archive_url(args.public, repo, name, info["name"], args.platform)
    if url is None:
        raise ValueError(f"cannot tell the version of {info['name']}")
    fetch_to(url, path)
    if info.get("hash") and not digest_matches(path, info["hash"]):
        raise ValueError(f"{info['name']} does not match its published hash")


def worker_failed(out):
    """Whether compose says that its worker for pictures failed: in the HTML
    report, as the YAML one begins with every tag there is."""
    hints = os.path.join(out, "hints")
    for name in os.listdir(hints) if os.path.isdir(hints) else []:
        if name.endswith(".html"):
            with open(os.path.join(hints, name), encoding="utf-8", errors="replace") as f:
                if "media-worker-error" in f.read():
                    return True
    return False


def compose_unit(cand, args, work, themes):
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
            zpa = os.path.join(downloads, info["name"])
            fetch_archive(args, cand["repo"], cand["name"], info, zpa)
            unpack(zpa, tree, only_extras=i > 0)
            os.remove(zpa)
            if i == 0:
                own = set(read_entries(tree))
        entries = prepare(tree, cand, themes, own)
        if not read_metainfo(tree):
            return [], {}
        out = os.path.join(work, "out", unit)
        os.makedirs(out, exist_ok=True)
        # Run from the units directory with the unit's relative name: compose
        # names some icons (fonts) after the unit's path.
        result = subprocess.run(
            [
                "appstreamcli",
                "compose",
                "--no-net",
                # Its default, JPEG XL, is not read by every software center.
                "--image-format=png",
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
        # Without its worker for pictures compose leaves out what has an icon.
        if worker_failed(out):
            raise ValueError("compose's media worker failed")
        with gzip.open(catalog, "rb") as f:
            data = f.read()
        components = []
        for cpt in ET.fromstring(data).findall("component") if data else []:
            if is_helper(cpt, entries, cand):
                log(f"  {cand['pkgname']}: {cpt.findtext('id')} is hidden from menus, leaving it out")
                continue
            for old in cpt.findall("pkgname"):
                cpt.remove(old)
            ET.SubElement(cpt, "pkgname").text = cand["pkgname"]
            components.append(cpt)
        # What compose found wrong with those it left out, per component.
        plain = re.sub(r"\x1b\[[0-9;]*m", "", result.stdout)
        for cid, tags in re.findall(r"(?m)^(\S+)\n((?:  E: .*\n?)+)", plain):
            if not any(c.findtext("id") == cid for c in components):
                tags = ", ".join(re.findall(r"E: (\S+)", tags))
                log(f"  {cand['pkgname']}: compose left out {cid}: {tags}")
        shown = [n for n, keys in entries.items() if n in own and is_shown(n, keys)]
        if shown and not any(c.get("type") in APP_TYPES for c in components):
            icons = ", ".join(sorted({entries[n].get("Icon", "none") for n in shown}))
            log(f"Warning: {cand['pkgname']}: no application for {', '.join(shown)} (icon: {icons})")
        else:
            # Those nobody finds, though menus show them.
            named = {n for c in components for n in [*launchables(c), c.findtext("id")]}
            left = [n for n in shown if n not in named and n.removesuffix(".desktop") not in named]
            if left:
                log(f"  {cand['pkgname']}: in menus, but not in the catalog: {', '.join(left)}")
        present(components, cand)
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
    ap.add_argument("--previous", default="index/appstream/catalog.json")
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--refresh-all", action="store_true", help="compose every archive again")
    args = ap.parse_args()

    header, entries = read_index(args.platform)
    lists = read_file_lists(header)
    cands = candidates(lists, entries)
    log(f"AppStream catalog: {len(cands)} archive(s) with MetaInfo or desktop entries")

    prev_units, prev_components, prev_icons = ({}, {}, {})
    if not args.refresh_all:
        prev_units, prev_components, prev_icons = previous_catalog(args.previous)

    work = tempfile.mkdtemp(prefix="appstream-")
    themes = Themes(lists, entries, args, work)
    units = {}
    components = []
    icons = {}
    to_compose = []
    for cand in cands:
        state = unit_state(cand, themes)
        if state and prev_units.get(cand["key"]) == state:
            reused = prev_components.get(cand["pkgname"], [])
            units[cand["key"]] = state
            components.extend(reused)
            for size, files in collect_icons(reused, prev_icons).items():
                icons.setdefault(size, {}).update(files)
        else:
            to_compose.append(cand)
    log(f"AppStream catalog: reusing {len(cands) - len(to_compose)}, composing {len(to_compose)}")

    try:
        with concurrent.futures.ThreadPoolExecutor(max_workers=max(1, args.jobs)) as pool:
            futures = {pool.submit(compose_unit, c, args, work, themes): c for c in to_compose}
            for fut in concurrent.futures.as_completed(futures):
                cand = futures[fut]
                try:
                    found, found_icons = fut.result()
                except Exception as e:  # noqa: BLE001 - one archive never fails the catalog
                    log(f"  {cand['pkgname']}: failed: {e}")
                    continue
                log(f"  {cand['pkgname']}: {len(found)} component(s)")
                units[cand["key"]] = unit_state(cand, themes)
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
        json.dump(pointer, f, indent=2, sort_keys=False)
        f.write("\n")
    apps = [c for c in unique if c.get("type") in APP_TYPES]
    incomplete = [(c, lacking(c)) for c in apps if lacking(c)]
    log(f"Applications: {len(apps)}, of which {len(incomplete)} lack something:")
    for cpt, what in incomplete:
        log(f"  {cpt.findtext('pkgname')} ({cpt.findtext('id')}): no {', '.join(what)}")
    log(f"AppStream catalog: {len(unique)} component(s), {sum(len(v) for v in used.values())} icon(s)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
