#!/usr/bin/env python3
"""Check the names of sub-packages.

Usage:
  python3 -I scripts/check-names.py

Refuses sub-packages called like a standard one but spelled differently
(`devel` for `dev`, see CONTRIBUTING.md), and dependencies on a sub-package
that the recipe they name does not have, such as after a rename. Exits with 1
if there are any. Reads the recipes as text.
"""
import os
import re
import subprocess
import sys

STANDARD = {
    "devel": "dev",
    "doc": "docs",
    "lib": "libs",
}
STRING = re.compile(r'"([^"\n]*)"')
SUBS = re.compile(r"(?ms)^\tsub_packages = \{(.*?)\}")
# What follows `:` can be a description, too: that has more than one word.
DEPENDENCY = re.compile(r'"zoi:(?:#zoidberg)?@([\w.+/-]+):([\w.+-]+)(?=["@:<>=~^])')
COMMENT = re.compile(r"(?m)^\s*--.*$")


def main():
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    os.chdir(root)
    listed = subprocess.run(
        ["git", "ls-files", "-co", "--exclude-standard", "*.pkg.lua"],
        capture_output=True, text=True, check=True,
    ).stdout.split("\n")
    recipes = {}
    for path in listed:
        if path and os.path.exists(path):
            with open(path, encoding="utf-8") as f:
                recipes[os.path.dirname(path)] = COMMENT.sub("", f.read())
    subs = {
        name: set(STRING.findall(m.group(1))) if (m := SUBS.search(text)) else set()
        for name, text in recipes.items()
    }

    problems = []
    for name, text in sorted(recipes.items()):
        for sub in sorted(subs[name] & set(STANDARD)):
            problems.append(f"@{name}:{sub}: call it {STANDARD[sub]}")
        for package, sub in sorted(set(DEPENDENCY.findall(text))):
            # A recipe can add sub-packages with code (`sub_packages = names`).
            if subs.get(package) and sub not in subs[package]:
                problems.append(f"@{name} depends on @{package}:{sub}, which does not exist")

    print(f"{len(recipes)} recipes, {len(problems)} problem(s).")
    for problem in problems:
        print(f"- {problem}")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
