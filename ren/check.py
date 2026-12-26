"""check.py OLD NEW BEFORE AFTER [PINNED...]: what became of each package."""
import json, sys
import tree

old, new, before, after, *pins = sys.argv[1:]
o, n, r = tree.load(old), tree.load(new), tree.renames(new)
before, after = json.load(open(before)), json.load(open(after))
bad = 0


def problem(*a):
    global bad
    bad += 1
    print("PROBLEM", *a)


base = lambda p: p.split(":")[0]
have = {}
for p in after:
    have.setdefault(base(p), []).append(p)
installed = {}
for p, s in before.items():
    installed.setdefault(base(p), []).append(p)
renamed = missing = 0
into = {}
for k, targets in r.items():
    if k not in before and k not in installed:
        missing += 1
        print("not installed before:", k)
        continue
    renamed += 1
    parts = [k] if k in before else installed[k]
    t, sub = targets[0]
    still = [p for p in parts if p in after]
    news = [p for p in have.get(t, []) if sub is None or p in (f"{t}:{sub}", t)]
    if k in pins:
        if not still:
            problem("pinned, but gone:", k, "->", have.get(t))
        elif news and t not in installed:
            problem("pinned, but the new name is there too:", k, news)
        continue
    if still and news:
        problem("side by side:", still, news)
    elif still:
        problem("not renamed:", still, "->", t, sub or "")
    elif not news:
        problem("gone without its replacement:", parts, "->", t, sub or "")
    for p in news:
        into.setdefault(p, set()).update(parts)
wrong = 0
for p, olds in into.items():
    was = {before[x]["reason"] for x in olds} | ({before[p]["reason"]} if p in before else set())
    want = "direct" if "direct" in was else "dependency"
    # A piece that only came along is a dependency of the main one.
    if after[p]["reason"] != want:
        pieces = [after[x]["reason"] for x in have[base(p)]]
        if want == "direct" and "direct" in pieces:
            continue
        wrong += 1
        problem("reason changed:", sorted(olds), was, "->", p, after[p]["reason"])
print(f"{renamed} renamed packages were installed ({missing} not), {wrong} with another reason")
for p in before:
    if p in after or base(p) in r or p in r:
        continue
    if base(p) in have:
        print("part changed:", p, "->", have[base(p)])
    elif base(p) not in n:
        problem("gone, recipe is not in the new tree:", p)
    else:
        problem("gone, though its recipe is there:", p)
for p in after:
    if base(p) not in n and base(p) not in pins:
        problem("kept, but its recipe is gone:", p, after[p]["version"])
extra = [p for p in after if p not in before and p not in into]
print(len(extra), "new packages:", " ".join(sorted(extra))[:3000])
owners = {}
for p, s in after.items():
    for f in s["files"]:
        if "/standin/" in f:
            owners.setdefault(f, []).append(p)
for f, ps in owners.items():
    if len(ps) > 1:
        problem("two owners:", f, ps)
print("PROBLEMS:", bad)
