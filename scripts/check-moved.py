#!/usr/bin/env python3
"""Name recipes that were moved, renamed or deleted without a successor.

Usage:
  python3 -I scripts/check-moved.py [<commit>]

Compares the recipes of the working tree with those of <commit> (default:
origin/main). Whoever has a package installed whose recipe is gone keeps its
last build forever, and gets file conflicts once other packages need its
successor. So the old ID has to be in the new recipe's `replaces` (or
`sub_replaces`), or in obsolete.yaml, with a version range that includes the
old recipe's version. Also named: sub-packages the successor lacks, and an old
ID that several recipes claim (Zoi then replaces nothing).

Exits with 1 if there is something to fix. Reads the recipes as text, so a
version that is not a plain string is only reported as not checked.
"""
import os
import re
import subprocess
import sys

STRING = re.compile(r'"([^"]+)"')
ENTRY = re.compile(r"@?([\w.+/-]+)(?::([\w.+-]+))?(?:@?([<>=^~].*|\d.*))?$")


def git(*args):
    r = subprocess.run(["git", *args], capture_output=True, text=True)
    return r.stdout if r.returncode == 0 else None


def recipe_id(path):
    """main/kde/qt6/base/base.pkg.lua -> main/kde/qt6/base"""
    folder, _, name = path.rpartition("/")
    return folder if name == folder.rpartition("/")[2] + ".pkg.lua" else None


def field(text, name):
    """The source of a top-level field of metadata()."""
    m = re.search(rf"\n\t{name} = (\{{.*?\n\t\}}|[^\n]*?),?(?=\n)", text, re.S)
    if not m:
        return ""
    value = m.group(1)
    if value.startswith("{") and "}" in value.split("\n")[0]:
        value = value.split("\n")[0]
    return re.sub(r"(?m)--.*$", "", value)


def version(text):
    value = field(text, "version")
    if m := STRING.fullmatch(value):
        return m.group(1)
    m = re.search(rf'(?m)^local {re.escape(value)} = (?:ZOI\.VERSION or )?"([^"]+)"', text)
    return m.group(1) if m else None


def key(v):
    return [(1, int(p)) if p.isdigit() else (0, p) for p in re.findall(r"\d+|[a-z]+", v.lower())]


def in_range(v, wanted):
    """Whether v fits `<=1.2`, `>=1, <2` or `1.2`; None if that is unclear."""
    for part in filter(None, (p.strip() for p in (wanted or "").split(","))):
        m = re.fullmatch(r"(<=|>=|<|>|==?)?\s*([\w.+-]+)", part)
        if not m or v is None:
            return None
        op, a, b = m.group(1) or "=", key(v), key(m.group(2))
        a += [(1, 0)] * (len(b) - len(a))
        b += [(1, 0)] * (len(a) - len(b))
        if not {"<=": a <= b, ">=": a >= b, "<": a < b, ">": a > b}.get(op, a == b):
            return False
    return True


def main():
    base = sys.argv[1] if len(sys.argv) > 1 else "origin/main"
    os.chdir(git("rev-parse", "--show-toplevel").strip())
    listed = git("ls-tree", "-r", "--name-only", base)
    if listed is None:
        print(f"{base} is not in this clone: nothing to compare with.")
        return 0
    before = {i: p for p in listed.split("\n") if (i := recipe_id(p))}
    now = {i: p for p in git("ls-files", "-co", "--exclude-standard").split("\n") if (i := recipe_id(p)) and os.path.exists(p)}

    claims = {}  # old ID -> [(old sub-package, range, successor or None, its sub-packages)]
    for new, path in now.items():
        with open(path, encoding="utf-8") as f:
            text = f.read()
        subs = set(STRING.findall(field(text, "sub_packages")))
        for name in ("replaces", "sub_replaces"):
            for entry in STRING.findall(field(text, name)):
                # Not a key such as ["software-center"] = { ... }.
                if entry.startswith("@") and (m := ENTRY.match(entry)):
                    claims.setdefault(m.group(1), []).append(
                        (m.group(2), m.group(3), new, subs if name == "replaces" else None)
                    )
    if os.path.exists("obsolete.yaml"):
        with open("obsolete.yaml", encoding="utf-8") as f:
            for entry in re.findall(r'(?m)^\s*- package: "?([^"\n]+)"?', f.read()):
                if m := ENTRY.match(entry):
                    claims.setdefault(m.group(1), []).append((m.group(2), m.group(3), None, None))

    problems = []
    gone = sorted(set(before) - set(now))
    for old in gone:
        text = git("show", f"{base}:{before[old]}")
        v, subs = version(text), set(STRING.findall(field(text, "sub_packages")))
        entries = claims.get(old, [])
        if not entries:
            problems.append(
                f"@{old} is gone: add replaces = {{ \"@{old}<={v or 'VERSION'}\" }} to its new recipe, "
                "or list it in obsolete.yaml"
            )
            continue
        fits = [(e, in_range(v, e[1])) for e in entries]
        if None in [r for _, r in fits]:
            print(f"Not checked: whether the entries for @{old} include its version {v}.")
        fits = [e for e, r in fits if r is not False]
        if not fits:
            problems.append(f"@{old}: its last version is {v}, which no entry for it includes ({entries[0][1]})")
        named = {e[0] for e in fits if e[0]}
        whole = [e for e in fits if not e[0]]
        if len({e[2] for e in whole}) > 1:
            problems.append(f"@{old} is claimed by several recipes: {', '.join(sorted(str(e[2]) for e in whole))}")
        if whole and whole[0][3] is not None and (lost := subs - named - whole[0][3]):
            problems.append(f"@{old}: @{whole[0][2]} has no sub-package {', '.join(sorted(lost))}")
        if fits and not whole and (lost := subs - named):
            problems.append(f"@{old}: nothing replaces its sub-package {', '.join(sorted(lost))}")
    for old in sorted(set(claims) & set(now)):
        if [e for e in claims[old] if e[2] and e[2] != old and not e[0]]:
            with open(now[old], encoding="utf-8") as f:
                v = version(f.read())
            if any(in_range(v, e[1]) for e in claims[old] if e[2] and not e[0]):
                problems.append(f"@{old} still exists at {v}, but @{claims[old][0][2]} replaces that version")

    print(f"{len(gone)} recipes gone since {base}, {len(problems)} to fix.")
    for p in problems:
        print(f"- {p}")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
