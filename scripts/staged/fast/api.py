"""Reads what plan.py needs from Zoidberg's public API (IPv4, no token, only GET).

    api.py published OUT.json   which package versions are published
    api.py jobs OUT.json        durations of the builds of main's pipelines
    api.py pipeline ID OUT.json the jobs of a pipeline and its child pipelines
"""

import concurrent.futures
import gzip
import http.client
import json
import os
import socket
import sys
import threading
import time
from pathlib import Path

HOST = "gitlab.com"
API = "/api/v4/projects/71125308/"
# A pipeline that ended: its jobs stay as they are until its updated_at changes.
ENDED = {"success", "failed", "canceled", "skipped"}
_open = threading.local()
_lookup = socket.getaddrinfo
socket.getaddrinfo = lambda *a, **k: [r for r in _lookup(*a, **k) if r[0] == socket.AF_INET]


def request(path):
    """(status, headers, body) over this thread's open connection."""
    if getattr(_open, "to", None) is None:
        _open.to = http.client.HTTPSConnection(HOST, timeout=60)
    try:
        _open.to.request("GET", path, headers={"Accept-Encoding": "gzip", "User-Agent": "plan.py"})
        r = _open.to.getresponse()
        body = r.read()
    except BaseException:
        _open.to.close()
        _open.to = None
        raise
    if r.headers.get("Content-Encoding") == "gzip":
        body = gzip.decompress(body)
    return r.status, r.headers, body


def ask(path):
    """(status, headers, body), once GitLab answers: 200 or a definite no."""
    for attempt in range(7):
        wait = 0
        try:
            status, headers, body = request(API + path)
            if status not in (429, 500, 502, 503, 504):
                return status, headers, body
            error, wait = f"HTTP {status}", int(headers.get("Retry-After") or 0)
        except (OSError, EOFError, http.client.HTTPException) as e:
            error = e
        time.sleep(min(60, max(wait, 2 * (attempt + 1))))
    sys.exit(f"{path}: {error}: try again later")


def get(path):
    for _ in range(3):
        status, headers, body = ask(path)
        if status != 200:
            sys.exit(f"{path}: HTTP {status}")
        try:
            return json.loads(body), headers
        except ValueError:
            time.sleep(5)  # a page of HTML instead
    sys.exit(f"{path}: no JSON: try again later")


def pages(path, limit=1000):
    """All entries of a list. New ones move the others to later pages while
    they are read: read again until every entry is there."""
    for _ in range(5):
        found, total = read_pages(path, limit)
        unique = list({e["id"]: e for e in found}.values())
        if total is None or len(unique) >= total:
            return unique
    sys.exit(f"{path}: the list keeps changing: try again later")


def read_pages(path, limit):
    """(entries, how many there are or None)"""
    join = "&" if "?" in path else "?"
    first, headers = get(f"{path}{join}per_page=100&page=1")
    total = headers.get("x-total-pages")
    if total and int(total) > 1:
        rest = range(2, min(limit, int(total)) + 1)
        with concurrent.futures.ThreadPoolExecutor(12) as pool:
            for part, _ in pool.map(lambda n: get(f"{path}{join}per_page=100&page={n}"), rest):
                first += part
        return first, int(headers["x-total"]) if int(total) <= limit else None
    page = headers.get("x-next-page")
    while page and int(page) <= limit:
        part, headers = get(f"{path}{join}per_page=100&page={page}")
        first += part
        page = headers.get("x-next-page")
    return first, None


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


def raw_jobs(pipeline, cache):
    """A pipeline's jobs. Whether it ended, and when it last changed, is always
    asked; its jobs only when that differs from what `cache` has."""
    read = lambda: pages(f"pipelines/{pipeline}/jobs?include_retried=true")
    if not cache:
        return read()
    now, _ = get(f"pipelines/{pipeline}")
    key = [now["status"], now["updated_at"]]
    f = Path(cache, f"{pipeline}.json")
    if now["status"] in ENDED and f.exists():
        try:
            old = json.loads(f.read_text())
            if old["key"] == key:
                return old["jobs"]
        except (ValueError, KeyError, TypeError):
            pass  # cut off by a crash
    jobs = read()
    if now["status"] in ENDED:
        keep = ("id", "name", "status", "duration", "tag_list", "started_at", "finished_at", "failure_reason", "allow_failure")
        Path(cache).mkdir(parents=True, exist_ok=True)
        part = f.with_suffix(f".{os.getpid()}")
        part.write_text(json.dumps({"key": key, "jobs": [{k: j.get(k) for k in keep} for j in jobs]}))
        part.replace(f)
    return jobs


def pipeline_jobs(pipeline, cache=None):
    out = [job(j, pipeline, 0) for j in raw_jobs(pipeline, cache)]
    for b in get(f"pipelines/{pipeline}/bridges")[0]:
        child = (b.get("downstream_pipeline") or {}).get("id")
        if child:
            out += [job(j, pipeline, child) for j in raw_jobs(child, cache)]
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
