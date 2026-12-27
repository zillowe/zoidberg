"""whole.py make OLD NEW: gives OLD recipes in one piece of the packages with
several main_subs, and notes what they are split into.
whole.py check NEW ROOT BEFORE AFTER: what became of them."""
import json, os, re, sys
import tree

NAMES = ["audit", "apparmor", "bind", "gdb", "ntfs-3g", "qemu", "linux-tools"]
RECIPE = """metadata({
	name = "%s",
	repo = "core",
	version = "0.1",
	description = "In one piece",
	license = "MIT",
	maintainer = { name = "t", email = "t@example.com" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
})
"""


def split(new, pkg):
    """The name of pkg in the tree new, its main_subs and its version"""
    to = tree.renames(new).get(pkg, [(pkg, None)])[0][0]
    text = tree.load(new)[to]["text"]
    return to, re.findall(r'"([^"]+)"', tree.field(text, "main_subs")), tree.load(new)[to]["subs"]


slot = lambda pkg: pkg[1:].replace("/", "_")
if sys.argv[1] == "make":
    old, new = sys.argv[2:]
    out = {}
    for name in NAMES:
        path = f"{old}/core/{name}/{name}.pkg.lua"
        if name != "audit":
            assert os.path.exists(path), path
            open(path, "w").write(RECIPE % name)
        assert "sub_packages = " not in open(path).read(), path
        to, mains, subs = split(new, f"@core/{name}")
        assert len(mains) > 1, (to, mains)
        out[f"@core/{name}"] = sorted({*mains, *subs})
        print("whole:", name, "->", to, mains)
    json.dump(out, open("/w/wholes.json", "w"))
    sys.exit()
new, root, before, after = sys.argv[2:]
before, after = json.load(open(before)), json.load(open(after))
bad = 0
for name in NAMES:
    pkg = f"@core/{name}"
    if pkg not in before:
        print("PROBLEM not installed in one piece:", pkg)
        continue
    to, mains, _ = split(new, pkg)
    if pkg in after:
        print("PROBLEM still in one piece:", pkg)
    for sub in mains:
        piece = after.get(f"{to}:{sub}")
        if piece is None:
            print("PROBLEM missing:", f"{to}:{sub}")
            continue
        if piece["reason"] != "direct":
            print("PROBLEM not there for the user:", f"{to}:{sub}")
        path = f"{root}/usr/share/standin/{slot(pkg)}.{sub}"
        text = open(path).read() if os.path.exists(path) else "no file"
        if f"of {to} " not in text or not text.rstrip().endswith(sub):
            print("PROBLEM file of the earlier build:", path, text.strip())
    if os.path.exists(f"{root}/usr/share/standin/{slot(pkg)}.gone"):
        print("PROBLEM left behind:", f"{slot(pkg)}.gone")
    print("checked:", pkg, "->", to, mains)
