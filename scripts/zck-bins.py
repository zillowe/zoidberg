#!/usr/bin/env python3
"""Print `<package>\\t/usr/bin/<command>` for every command in cached dnf
metadata (primary.xml.zck), for scripts/gen-compat.py.

Usage: python3 -I scripts/zck-bins.py <primary.xml.zck>... > bins.txt

Reads the cache only (no network). dnf5 needs the separate file lists for
any path query, but primary.xml already lists every file in /usr/bin. The
zchunk container is unpacked here with the `zstd` command: a header indexes
zstd-compressed chunks, the first optionally a dictionary for the rest.
"""
import re
import subprocess
import sys
import tempfile

# zchunk hash types: SHA-1, SHA-256, SHA-512, SHA-512 truncated to 128 bits.
CHECKSUM_LEN = {0: 20, 1: 32, 2: 64, 3: 16}


def read_int(data, pos):
    """zchunk's variable-length integer: 7 bits a byte, the last one with
    the high bit set."""
    value, shift = 0, 0
    while True:
        byte = data[pos]
        pos += 1
        value |= (byte & 0x7F) << shift
        shift += 7
        if byte & 0x80:
            return value, pos


def unpack(path):
    data = open(path, "rb").read()
    if data[:5] != b"\0ZCK1":
        raise SystemExit(f"{path}: not a zchunk file")
    pos = 5
    header_cksum_type, pos = read_int(data, pos)
    header_size, pos = read_int(data, pos)
    pos += CHECKSUM_LEN[header_cksum_type]
    data_start = pos + header_size
    # Preface: the data checksum, flags, compression type, optional elements.
    pos += CHECKSUM_LEN[header_cksum_type]
    flags, pos = read_int(data, pos)
    compression, pos = read_int(data, pos)
    if compression != 2:
        raise SystemExit(f"{path}: compression {compression}, not zstd")
    if flags & 2:
        count, pos = read_int(data, pos)
        for _ in range(count):
            _, pos = read_int(data, pos)
            size, pos = read_int(data, pos)
            pos += size
    # Index: one entry for the dictionary, then one per data chunk.
    _, pos = read_int(data, pos)
    chunk_cksum_type, pos = read_int(data, pos)
    count, pos = read_int(data, pos)
    chunks = []
    for _ in range(count):
        pos += CHECKSUM_LEN[chunk_cksum_type]
        if flags & 1:
            _, pos = read_int(data, pos)
        length, pos = read_int(data, pos)
        _, pos = read_int(data, pos)
        chunks.append(length)
    offset = data_start
    with tempfile.TemporaryDirectory() as tmp:
        dict_len = chunks[0]
        args = ["zstd", "-dcq"]
        if dict_len:
            dict_path = f"{tmp}/dict"
            raw = data[offset:offset + dict_len]
            out = subprocess.run(["zstd", "-dcq"], input=raw, capture_output=True, check=True)
            open(dict_path, "wb").write(out.stdout)
            args += ["-D", dict_path]
        offset += dict_len
        body = data[offset:offset + sum(chunks[1:])]
        return subprocess.run(args, input=body, capture_output=True, check=True).stdout.decode(
            "utf-8", "replace"
        )


PACKAGE = re.compile(r"<package type=\"rpm\">(.*?)</package>", re.S)
NAME = re.compile(r"<name>([^<]+)</name>")
ARCH = re.compile(r"<arch>([^<]+)</arch>")
FILE = re.compile(r"<file(?: type=\"[a-z]+\")?>/usr/bin/([^</]+)</file>")

for path in sys.argv[1:]:
    xml = unpack(path)
    for block in PACKAGE.findall(xml):
        arch = ARCH.search(block)
        if arch and arch.group(1) not in ("x86_64", "noarch"):
            continue
        name = NAME.search(block).group(1)
        for command in FILE.findall(block):
            print(f"{name}\t/usr/bin/{command}")
