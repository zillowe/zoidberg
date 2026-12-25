"""Reads what plan.py needs from Zoidberg's public API (IPv4, no token, only GET).

    api.py published OUT.json   which package versions are published
    api.py jobs OUT.json        durations of the builds of main's pipelines
    api.py pipeline ID OUT.json the jobs of a pipeline and its child pipelines
"""

import concurrent.futures
import json
import socket
import sys
import time
import urllib.error
import urllib.request

API = "https://gitlab.com/api/v4/projects/71125308/"
_lookup = socket.getaddrinfo
socket.getaddrinfo = lambda *a, **k: [r for r in _lookup(*a, **k) if r[0] == socket.AF_INET]


def get(path):
    for attempt in range(7):
        try:
            with urllib.request.urlopen(API + path, timeout=60) as r:
                return json.load(r), r.headers
        except urllib.error.HTTPError as e:
            if e.code not in (429, 500, 502, 503, 504):
                raise
            error, wait = e, int(e.headers.get("Retry-After") or 0)
        except (OSError, ValueError) as e:
            error, wait = e, 0
        time.sleep(min(60, max(wait, 2 * (attempt + 1))))
    raise error


def pages(path, limit=1000):
    join = "&" if "?" in path else "?"
    first, headers = get(f"{path}{join}per_page=100&page=1")
    total = headers.get("x-total-pages")
    if total and int(total) > 1:
        rest = range(2, min(limit, int(total)) + 1)
        with concurrent.futures.ThreadPoolExecutor(6) as pool:
            for part, _ in pool.map(lambda n: get(f"{path}{join}per_page=100&page={n}"), rest):
                first += part
        return first
    page = headers.get("x-next-page")
    while page and int(page) <= limit:
        part, headers = get(f"{path}{join}per_page=100&page={page}")
        first += part
        page = headers.get("x-next-page")
    return first


def published():
    out = {}
    for p in pages("packages?package_type=generic&order_by=created_at&sort=desc"):
        out.setdefault(p["name"], []).append(p["version"])
    return out


def job(j, pipeline, child):
    return {
        "id": j["id"],
        "name": j["name"],
        "status": j["status"],
        "seconds": j["duration"],
        "tag": (j["tag_list"] or [""])[0],
        "started": j["started_at"],
        "finished": j["finished_at"],
        "failure": j.get("failure_reason"),
        # Exit code 42 (an ABI break, published) turns this on.
        "allowed": j["allow_failure"],
        "pipeline": pipeline,
        "child": child,
    }


def pipeline_jobs(pipeline):
    out = [job(j, pipeline, 0) for j in pages(f"pipelines/{pipeline}/jobs?include_retried=true")]
    for b in get(f"pipelines/{pipeline}/bridges")[0]:
        child = (b.get("downstream_pipeline") or {}).get("id")
        if child:
            out += [job(j, pipeline, child) for j in pages(f"pipelines/{child}/jobs?include_retried=true")]
    return out


def all_jobs():
    ids = [p["id"] for p in pages("pipelines?ref=main") if p["status"] != "skipped"]
    with concurrent.futures.ThreadPoolExecutor(5) as pool:
        return [j for jobs in pool.map(pipeline_jobs, ids) for j in jobs]


if __name__ == "__main__":
    if sys.argv[1:2] == ["published"]:
        data = published()
    elif sys.argv[1:2] == ["jobs"]:
        data = all_jobs()
    elif sys.argv[1:2] == ["pipeline"]:
        data = pipeline_jobs(int(sys.argv[2]))
    else:
        sys.exit(__doc__)
    with open(sys.argv[-1], "w") as f:
        json.dump(data, f, indent=0, sort_keys=True)
    print(len(data), "entries", file=sys.stderr)
