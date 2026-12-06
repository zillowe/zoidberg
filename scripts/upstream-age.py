#!/usr/bin/env python3
"""Date each package's newest upstream release, from its nvchecker.toml.

Usage: python3 -I scripts/upstream-age.py <zoidberg-dir> > ages.tsv

Prints `<package dir>\t<source>\t<newest release date or ?>\t<how>`. Used to
find upstreams with no release for years, whose update checks then follow
Arch Linux (source = "archpkg"). Dates come from GitHub's tags/releases
feeds (no API rate limit), GitLab's tags API, PyPI, MetaCPAN, crates.io and
npm. Other sources (regex on web pages, git on other hosts) print `?`.
"""
import json
import os
import re
import sys
import tomllib
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor

UA = {"User-Agent": "zoidberg-upstream-age"}


def get(url, accept=None):
    headers = dict(UA)
    if accept:
        headers["Accept"] = accept
    for _ in range(4):
        try:
            req = urllib.request.Request(url, headers=headers)
            with urllib.request.urlopen(req, timeout=40) as r:
                return r.read().decode("utf-8", "replace")
        except urllib.error.HTTPError as e:
            if e.code in (404, 410):
                return None
        except Exception:  # noqa: BLE001
            pass
    return None


def github_date(repo, releases):
    feed = get(f"https://github.com/{repo}/{'releases' if releases else 'tags'}.atom")
    if not feed:
        return None
    dates = re.findall(r"<updated>(\d{4}-\d\d-\d\d)", feed)
    return max(dates) if dates else None


def gitlab_date(host, project):
    pid = urllib.parse.quote(project, safe="")
    data = get(f"https://{host}/api/v4/projects/{pid}/repository/tags?order_by=updated&per_page=5")
    if not data:
        return None
    try:
        tags = json.loads(data)
    except ValueError:
        return None
    dates = [t["commit"]["created_at"][:10] for t in tags if t.get("commit")]
    return max(dates) if dates else None


def date_for(entry):
    src = entry.get("source")
    if src == "github":
        return github_date(entry["github"], entry.get("use_latest_release")), "github feed"
    if src == "git":
        url = entry.get("git", "")
        m = re.match(r"https?://github\.com/([^/]+/[^/.]+)", url)
        if m:
            return github_date(m.group(1), False), "github tags feed"
        m = re.match(r"https?://(gitlab\.[^/]+)/(.+?)(?:\.git)?/?$", url)
        if m:
            return gitlab_date(m.group(1), m.group(2)), "gitlab tags"
        return None, "git elsewhere"
    if src == "gitlab":
        host = entry.get("host", "gitlab.com")
        return gitlab_date(host, entry["gitlab"]), "gitlab tags"
    if src == "pypi":
        data = get(f"https://pypi.org/pypi/{entry['pypi']}/json")
        if not data:
            return None, "pypi"
        rel = json.loads(data).get("releases", {})
        dates = [f["upload_time"][:10] for files in rel.values() for f in files]
        return (max(dates) if dates else None), "pypi"
    if src == "cpan":
        data = get(f"https://fastapi.metacpan.org/v1/release/{entry['cpan']}")
        return (json.loads(data).get("date", "")[:10] or None) if data else None, "metacpan"
    if src == "cratesio":
        data = get(f"https://crates.io/api/v1/crates/{entry['cratesio']}")
        return (json.loads(data)["crate"]["updated_at"][:10]) if data else None, "crates.io"
    if src == "npm":
        data = get(f"https://registry.npmjs.org/{entry['npm']}")
        return (json.loads(data).get("time", {}).get("modified", "")[:10] or None) if data else None, "npm"
    return None, src or "?"


def one(path):
    rel = os.path.dirname(os.path.relpath(path, root))
    try:
        cfg = tomllib.load(open(path, "rb"))
    except Exception:  # noqa: BLE001
        return rel, "?", "?", "unparsable"
    entry = next((v for k, v in cfg.items() if not k.startswith("__")), {})
    try:
        date, how = date_for(entry)
    except Exception as e:  # noqa: BLE001
        date, how = None, f"error {e}"
    return rel, entry.get("source", "?"), date or "?", how


root = sys.argv[1]
paths = []
for d, dirs, files in os.walk(root):
    dirs[:] = [x for x in dirs if x != ".git"]
    if "nvchecker.toml" in files and not os.path.relpath(d, root).startswith("zillowe"):
        paths.append(os.path.join(d, "nvchecker.toml"))
with ThreadPoolExecutor(6) as ex:
    for row in sorted(ex.map(one, sorted(paths))):
        print("\t".join(row))
