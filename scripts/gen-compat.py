#!/usr/bin/env python3
"""Write `compat` tables for ZoiOS-only recipes that have none.

Usage:
  python3 -I scripts/gen-compat.py <zoidberg-dir> <files-dir> [<dnf-provides> <dnf-bins>] [--dry-run]

<files-dir> holds the published `.zpa.files` lists, named
`<repo with / as __>__<name>[@<sub>].files` (scripts/fetch-files.py makes
them). <dnf-provides> is the output of
  dnf repoquery -C -q --arch x86_64,noarch --qf '%{name}\\t%{provides}\\n'
and <dnf-bins> the output of scripts/zck-bins.py on the cached primary.xml.zck
of the fedora and updates repositories (the /usr/bin files). Both come from
the cache (`--setopt=cachedir=/var/cache/libdnf5 --repo=fedora --repo=updates
-C`); a repository missing from it is silently left out, so check its errors.
They supply Fedora's package names for the `dnf` hints, the
package providing each library or installing each command; without them only
`pacman` hints are written (Zoidberg names its packages as Arch Linux does).

What a table asks of the host:
- libs: the sonames the package installs in /usr/lib (what dependents link);
- commands, only for packages without libraries: one command, chosen by
  pick_command().
Packages with neither get no table: an empty one would always be satisfied.
Recipes that already have `compat` or `sub_compat` are left alone.
"""
import json
import os
import re
import sys

# Arch Linux's name, where it differs from Zoidberg's (checked against
# archlinux.org), and the packages Arch does not have.
ARCH_NAMES = {"utf8proc": "libutf8proc", "python-cython": "cython"}
NOT_IN_ARCH = {"vi", "zoi", "python-sbom"}


def arch_name(repo, name):
    """The Arch Linux package name for a Zoidberg package, or None."""
    if repo == "core/python" and not name.startswith("python-"):
        name = "python-" + name
    elif repo == "core/perl":
        name = "perl-" + name
    name = ARCH_NAMES.get(name, name)
    return None if name in NOT_IN_ARCH else name


# The command to check, where the rules below pick a minor one.
PREFERRED_COMMAND = {"grub": "grub-install"}


def pick_command(name, sub, commands, bins, fedora_bins):
    """The one command a table checks: the one named after the sub-package
    or package; else one Fedora ships too, preferring a name related to the
    package (ssh for openssh), then the shortest; else the first."""
    for candidate in (sub, name):
        if candidate and candidate in commands:
            return candidate
    if PREFERRED_COMMAND.get(name) in commands:
        return PREFERRED_COMMAND[name]
    ordered = [b for b in bins if b in commands] or commands
    shipped = [c for c in ordered if c in fedora_bins]
    if shipped:
        stem = name.lower()

        def related(c):
            c = c.lower()
            return c in stem or stem in c

        return min(shipped, key=lambda c: (not related(c), len(c), c))
    return ordered[0]


SONAME = re.compile(r"^(lib[^/]+?\.so)\.(\d+(?:\.\d+)*)$")


def load_dnf(path):
    """soname -> Fedora package names, and the set of Fedora package names."""
    providers, names = {}, set()
    current = None
    with open(path, errors="replace") as fh:
        for line in fh:
            # The separator is a tab, or a literal backslash-t when the
            # format was quoted twice on its way to dnf.
            line = line.rstrip("\n").replace("\\t", "\t")
            if "\t" in line:
                current, line = line.split("\t", 1)
                names.add(current)
            if current and line.endswith("()(64bit)") and ".so" in line:
                providers.setdefault(line[: -len("()(64bit)")], set()).add(current)
    return providers, names


def load_dnf_bins(path):
    """command -> Fedora packages installing /usr/bin/<command>."""
    bins = {}
    current = None
    with open(path, errors="replace") as fh:
        for line in fh:
            line = line.rstrip("\n").replace("\\t", "\t")
            if "\t" in line:
                current, line = line.split("\t", 1)
            if current and line.startswith("/usr/bin/") and line.count("/") == 3:
                bins.setdefault(line[len("/usr/bin/"):], set()).add(current)
    return bins


def libs_and_commands(lines):
    libs, commands = {}, []
    for line in lines:
        line = line.strip()
        if line.startswith("${usrroot}/usr/lib/"):
            name = line[len("${usrroot}/usr/lib/"):]
            if "/" in name:
                continue
            m = SONAME.match(name)
            if m:
                base, ver = m.groups()
                # The soname is the shortest version of each library.
                if base not in libs or len(ver) < len(libs[base]):
                    libs[base] = ver
        elif line.startswith("${usrroot}/usr/bin/"):
            name = line[len("${usrroot}/usr/bin/"):]
            if name and "/" not in name:
                commands.append(name)
    return sorted(f"{b}.{v}" for b, v in libs.items()), sorted(set(commands))


def lua_list(items, indent):
    quoted = [json.dumps(i) for i in items]
    one = "{ " + ", ".join(quoted) + " }"
    if len(one) + len(indent) < 90:
        return one
    inner = "".join(f"{indent}\t{q},\n" for q in quoted)
    return "{\n" + inner + indent + "}"


def table(spec, indent):
    out = "{\n"
    for key in ("libs", "commands"):
        if spec.get(key):
            out += f"{indent}\t{key} = {lua_list(spec[key], indent + chr(9))},\n"
    hints = spec.get("hints") or {}
    if hints:
        h = ", ".join(f"{k} = {json.dumps(v)}" for k, v in sorted(hints.items()))
        out += f"{indent}\thints = {{ {h} }},\n"
    return out + indent + "}"


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    dry = "--dry-run" in sys.argv
    root, files_dir = args[0], args[1]
    providers, fedora = load_dnf(args[2]) if len(args) > 2 else ({}, set())
    fedora_bins = load_dnf_bins(args[3]) if len(args) > 3 else {}
    index = json.load(open(os.path.join(root, "packages.json")))["packages"]

    written, skipped = 0, []
    for key, pkg in sorted(index.items()):
        repo, name = key[1:].rsplit("/", 1)
        # Zillowe's own packages exist nowhere else, so no host provides them.
        if repo == "zillowe" or repo.startswith("zillowe/"):
            continue
        recipe = os.path.join(root, repo, name, f"{name}.pkg.lua")
        if not os.path.exists(recipe):
            continue
        text = open(recipe).read()
        if "\tzoios = true,\n" not in text or re.search(r"^\t(sub_)?compat = \{", text, re.M):
            continue
        bins = pkg.get("bins") or []
        subs = pkg.get("sub_packages") or []
        main_subs = set(pkg.get("main_sub_packages") or ["main"])
        specs = {}
        for sub in subs or [None]:
            stem = repo.replace("/", "__") + "__" + name + (f"@{sub}" if sub else "")
            path = os.path.join(files_dir, stem + ".files")
            if not os.path.exists(path):
                continue
            libs, commands = libs_and_commands(open(path).read().splitlines())
            spec = {}
            if libs:
                spec["libs"] = libs
            elif commands:
                # One command: missing minor tools should not refuse a host.
                spec["commands"] = [pick_command(name, sub, commands, bins, fedora_bins)]
            else:
                continue
            hints = {}
            pacman = arch_name(repo, name)
            if pacman and (sub is None or sub in main_subs):
                hints["pacman"] = pacman
            if libs:
                # One Fedora package per library (Fedora may split them, as
                # pcre2-utf16), preferring the one named like this package;
                # Zoi passes the list to `dnf install` as it is.
                chosen = []
                for lib in libs:
                    found = providers.get(lib)
                    if not found or any(c in found for c in chosen):
                        continue
                    chosen.append(name if name in found else min(found, key=lambda n: (len(n), n)))
                if chosen:
                    hints["dnf"] = " ".join(chosen)
            elif spec.get("commands"):
                # The Fedora package installing the command, preferring the
                # one named like this package.
                found = fedora_bins.get(spec["commands"][0], set())
                for candidate in (sub, name):
                    if candidate and candidate in found:
                        hints["dnf"] = candidate
                        break
                else:
                    if found:
                        hints["dnf"] = min(found, key=lambda n: (len(n), n))
            if hints:
                spec["hints"] = hints
            specs[sub] = spec
        if not specs:
            skipped.append(key)
            continue

        comment = (
            "\t-- On other systems the host's own package stands in for this\n"
            "\t-- one (scripts/gen-compat.py, from the published file lists).\n"
        )
        if subs:
            body = "\tsub_compat = {\n"
            for sub, spec in specs.items():
                sub_key = sub if re.match(r"^[A-Za-z_][A-Za-z0-9_]*$", sub) else f"[{json.dumps(sub)}]"
                body += f"\t\t{sub_key} = {table(spec, chr(9) * 2)},\n"
            body += "\t},\n"
        else:
            body = f"\tcompat = {table(specs[None], chr(9))},\n"
        new = text.replace("\tzoios = true,\n", "\tzoios = true,\n" + comment + body, 1)
        if not dry:
            open(recipe, "w").write(new)
        written += 1
    print(f"wrote {written} tables; {len(skipped)} packages have no libraries or commands:")
    print(" ".join(skipped))


if __name__ == "__main__":
    main()
