"""pick.py OLD NEW: what to install to have every renamed package, those
that need them first: DEPENDENT lines, then OLD lines."""
import re, sys
import tree

old, new = sys.argv[1:]
o, r = tree.load(old), tree.renames(new)
print(len(r), "renames:", file=sys.stderr)
from collections import Counter
print(Counter(("sub" if t[0][1] else "split" if tree.load(new)[t[0][0]]["subs"] else "whole") for t in r.values()), file=sys.stderr)
for k, v in r.items():
    if len(v) > 1:
        print("CLAIMED TWICE", k, v, file=sys.stderr)
    if k.split(":")[0] not in o:
        print("NOT IN OLD TREE", k, v, file=sys.stderr)
runtime = {}
for i, x in o.items():
    t = x["text"]
    at = t.find("\n\truntime = {")
    runtime[i] = {"@" + m for m in re.findall(r'"zoi:@([\w.+/-]+)', t[at:] if at >= 0 else "")}
seen = set()
for k in r:
    b = k.split(":")[0]
    if any(b in runtime[s] for s in seen):
        continue
    d = sorted((i for i, n in runtime.items() if b in n and i != b), key=lambda i: (i in r, len(runtime[i]), i))
    if d:
        seen.add(d[0])
        print("DEPENDENT", d[0])
for k in r:
    b = k.split(":")[0]
    if b in o:
        print("OLD", b)
        for s in o[b]["subs"]:
            print("OLD", f"{b}:{s}")
