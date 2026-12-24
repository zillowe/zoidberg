#!/usr/bin/env python3
"""Unpacks what a live patch needs from a kernel's headers package.

Usage: unpack-headers.py HEADERS.zpa DIR

Writes the published kernel's .config, System.map, version and vmlinux to
DIR. A .zpa keeps its files by hash in pool/, and manifest.json says which
file each is.
"""

import json
import pathlib
import subprocess
import sys

WANTED = (".config", "System.map", "version", "vmlinux")


def entries(value):
    """Every {dest, hash} in the manifest."""
    if isinstance(value, dict):
        if "dest" in value and "hash" in value:
            yield value["dest"], value["hash"]
        for inner in value.values():
            yield from entries(inner)
    elif isinstance(value, list):
        for inner in value:
            yield from entries(inner)


def main():
    archive, out = sys.argv[1], pathlib.Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)

    def member(name, **kwargs):
        return subprocess.run(
            ["tar", "--zstd", "-xOf", archive, name], check=True, **kwargs
        )

    manifest = json.loads(member("manifest.json", stdout=subprocess.PIPE).stdout)
    found = {}
    for dest, digest in entries(manifest):
        directory, _, name = dest.rpartition("/")
        if name in WANTED and directory.endswith("/build"):
            found[name] = digest
    missing = [name for name in WANTED if name not in found]
    if missing:
        sys.exit(f"{archive} has no {', '.join(missing)}")
    for name, digest in found.items():
        with open(out / name, "wb") as file:
            member(f"./pool/{digest}", stdout=file)


if __name__ == "__main__":
    main()
