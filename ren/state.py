"""state.py ROOT OUT: the installed packages, by their manifests."""
import glob, json, os, re, sys

root, out = sys.argv[1:]
state = {}
for f in glob.glob(f"{root}/var/lib/zoi/pkgs/store/*/latest/manifest*"):
    b = os.path.basename(f)
    if not re.fullmatch(r"manifest(-.+)?\.(json|yaml)", b):
        continue
    if b == "manifest.yaml" and os.path.exists(f[:-4] + "json"):
        continue
    if b.endswith("json"):
        m = json.load(open(f))
    else:
        import yaml
        m = yaml.safe_load(open(f))
    pid = f"@{m['repo']}/{m['name']}" + (f":{m['sub_package']}" if m.get("sub_package") else "")
    reason = m["reason"] if isinstance(m["reason"], str) else next(iter(m["reason"]), str(m["reason"]))
    if pid in state:
        print("TWICE in the store:", pid, f)
    state[pid] = dict(version=f"{m['version']}-{m.get('revision', 1)}", reason=str(reason).split("(")[0].lower(),
                      files=[x for x in m.get("installed_files", [])])
json.dump(state, open(out, "w"), indent=1)
print(len(state), "installed,", sum(s["reason"] == "direct" for s in state.values()), "directly;",
      "reasons:", sorted({s["reason"] for s in state.values()}))
