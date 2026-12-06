"""Fetch the .zpa.files lists of every Zoidberg package (all sub-packages).

Usage: python3 -I gather.py <zoidberg-dir> <out-dir>
Writes <out-dir>/<repo__name>[@sub].files and <out-dir>/jobs.json.
"""
import json
import os
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor

API = "https://gitlab.com/api/v4/projects/71125308/packages/generic"
root, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
index = json.load(open(os.path.join(root, "packages.json")))["packages"]

jobs = []
for key, pkg in index.items():
    repo, name = key[1:].rsplit("/", 1)
    epoch = f"{pkg['epoch']}_" if pkg.get("epoch") else ""
    full = f"{epoch}{pkg['version']}-{pkg.get('revision') or '1'}"
    for sub in pkg.get("sub_packages") or [None]:
        jobs.append((f"{repo}/{name}", repo, name, pkg["version"], full, sub))


def fetch(job):
    rel, repo, name, version, full, sub = job
    reg = f"{repo.replace('/', '.')}.{name}"
    suffix = f".{sub}" if sub else ""
    dest = os.path.join(out, rel.replace("/", "__") + (f"@{sub}" if sub else "") + ".files")
    if os.path.exists(dest):
        return job, "cached"
    for v in (full, version):
        url = f"{API}/{reg}/{v}/{name}-{v}-linux-amd64{suffix}.zpa.files"
        for _ in range(3):
            try:
                with urllib.request.urlopen(url, timeout=60) as r:
                    data = r.read()
                open(dest, "wb").write(data)
                return job, "ok"
            except urllib.error.HTTPError:
                break
            except Exception:  # noqa: BLE001
                continue
    return job, "missing"


with ThreadPoolExecutor(8) as ex:
    results = list(ex.map(fetch, jobs))
meta = [dict(zip(("rel", "repo", "name", "version", "full", "sub"), j), status=s) for j, s in results]
json.dump(meta, open(os.path.join(out, "jobs.json"), "w"), indent=1)
print(len(meta), "archives;", sum(m["status"] != "missing" for m in meta), "found")
for m in meta:
    if m["status"] == "missing":
        print("missing:", m["rel"], m["sub"])
