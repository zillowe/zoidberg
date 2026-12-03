"""Rewrite Zoidberg recipes' pacman: build dependencies as zoi: packages.

A recipe is converted only when every one of its pacman: dependencies maps to
a Zoidberg package; the others are listed with what they still lack.
  pacman:base-devel  -> dropped (@core/base:dev is always the --pure root)
  pacman:<name>      -> zoi:@<repo>/<name>[:<sub>]

Usage: python3 convert_pure.py ZOIDBERG_DIR [--apply]
"""

import collections
import os
import re
import sys

root = sys.argv[1]
apply = "--apply" in sys.argv

recipes = sorted(
    os.path.join(dp, f)
    for dp, _, fs in os.walk(root)
    for f in fs
    if f.endswith(".pkg.lua") and "/.git" not in dp
)
# Package ID (without "@") of each recipe, by its Arch-style name:
# core/cmake -> "cmake"; the nested language packages core/python/six,
# core/perl/uri, core/ruby/x -> "python-six", "perl-uri", "ruby-x".
LANGS = ("python", "perl", "ruby", "lua51")
id_of = {}
for p in recipes:
    rel = os.path.relpath(p, root).split(os.sep)[:-1]
    if len(rel) == 2:
        id_of.setdefault(rel[1], "/".join(rel))
    elif len(rel) == 3 and rel[1] in LANGS:
        id_of[f"{rel[1]}-{rel[2]}"] = "/".join(rel)

# Arch package names that are a sub-package (or nothing) in Zoidberg.
ALIAS = {
    "util-linux-libs": "util-linux:libs",
    "libelf": "elfutils:libelf",
    "libldap": "openldap:libs",
    "libsasl": "cyrus-sasl:libs",
    "glib2-devel": "glib2:devel",
    "libutf8proc": "utf8proc",
}
# Ruby's default and bundled gems and tools, which Arch Linux packages
# separately; @core/ruby installs them all from the Ruby tarball.
RUBY_GEMS = {
    "rubygems", "ruby-bundler", "ruby-erb", "ruby-irb", "ruby-rdoc",
    "ruby-rake", "ruby-minitest", "ruby-test-unit", "ruby-power_assert",
    "ruby-racc", "ruby-rexml", "ruby-rbs", "ruby-typeprof", "ruby-debug",
    "ruby-bigdecimal", "ruby-csv", "ruby-base64", "ruby-json", "ruby-psych",
    "ruby-stdlib", "ruby-default-gems", "ruby-bundled-gems",
}
for g in RUBY_GEMS:
    ALIAS[g] = "ruby"
# Python packages whose Zoidberg name (the PyPI name) differs from Arch's.
ALIAS.update({
    "python-jinja": "python-jinja2",
    "python-sphinx-alabaster-theme": "python-alabaster",
    "python-roman-numerals-py": "python-roman-numerals",
    "python-sphinx_rtd_theme": "python-sphinx-rtd-theme",
    "python-typing_extensions": "python-typing-extensions",
    "python-lark-parser": "python-lark",
    "cython": "python-cython",
    "linux-headers": "linux:headers",
    "gcc-libs": "gcc:gcc-libs",
    "libgcc": "gcc:libgcc",
    "libstdc++": "gcc:libstdc++",
    "libgomp": "gcc:libgomp",
    "libatomic": "gcc:libatomic",
    "libgfortran": "gcc:libgfortran",
    "procps": "procps-ng",
    "llvm-libs": "llvm:libs",
    "llvm-lit": "llvm:lit",
    "clang": "llvm:clang",
    "clang-libs": "llvm:clang-libs",
    "compiler-rt": "llvm:compiler-rt",
    "lld": "llvm:lld",
    "cargo": "rust",
    "rustfmt": "rust",
    "rust-src": "rust:src",
    "rustc-dev": "rust:dev",
    "tree-sitter-cli": "tree-sitter:cli",
    "python-maturin": "maturin:python",
    "python-yaml": "python-pyyaml",
    "python-mdit_py_plugins": "python-mdit-py-plugins",
    "llvm22-libs": "llvm22:libs",
    "clang22": "llvm22:clang",
    "lld22": "llvm22:lld",
})
# Zoidberg names that are not the Arch package of the same name.
NOT_THE_SAME = set()  # (@zillowe/rust is a project template; @core/rust wins)


def target(name):
    if name == "base-devel":
        return ""  # dropped
    mapped = ALIAS.get(name, name)
    base, _, sub = mapped.partition(":")
    if base in NOT_THE_SAME or base not in id_of:
        return None
    return f"zoi:@{id_of[base]}" + (f":{sub}" if sub else "")


DEP = re.compile(r'"pacman:([a-z0-9+._-]+)"')
converted, blocked = [], {}
for p in recipes:
    s = open(p).read()
    names = DEP.findall(s)
    if not names:
        continue
    missing = sorted({n for n in names if target(n) is None})
    if missing:
        blocked[p] = missing
        continue
    converted.append(p)
    if not apply:
        continue

    out = []
    for line in s.split("\n"):
        # One dependency per line: rewrite, drop base-devel, drop a
        # duplicate of a dependency already in this list.
        m = re.fullmatch(r'(\s*)"pacman:([a-z0-9+._-]+)",?', line)
        if m:
            t = target(m.group(2))
            if not t:
                continue
            new = f'{m.group(1)}"{t}",'
            if new in out[-40:]:
                continue
            out.append(new)
            continue
        # Inline lists: required = { "pacman:a", "pacman:b" }
        if DEP.search(line):
            items = re.findall(r'"([^"]+)"', line)
            seen, kept = set(), []
            for it in items:
                if it.startswith("pacman:"):
                    it = target(it[len("pacman:"):])
                if it and it not in seen:
                    seen.add(it)
                    kept.append(f'"{it}"')
            line = re.sub(r"\{[^}]*\}", "{ " + ", ".join(kept) + " }", line)
        out.append(line)
    open(p, "w").write("\n".join(out))

print(f"recipes with pacman: deps: {len(converted) + len(blocked)}")
print(f"converted: {len(converted)}{'' if apply else ' (dry run)'}")
print(f"blocked: {len(blocked)}")
need = collections.Counter(n for m in blocked.values() for n in m)
print("still needed:", ", ".join(f"{k}({v})" for k, v in need.most_common()))
