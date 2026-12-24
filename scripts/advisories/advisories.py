#!/usr/bin/env python3
"""Look for security advisories about the packages in this registry.

Every package's current version is checked against:
  - OSV.dev: the upstream Git repository, PyPI, crates.io, npm and Hackage,
    and the advisories of openSUSE Tumbleweed and Wolfi;
  - Alpine Linux's and Debian's security trackers;
  - CVE.org, for the severity and description other databases lack;
  - CISA's list of vulnerabilities known to be exploited.

What Zoidberg has no `.sec.yaml` for is listed in the "Security Advisories
Dashboard" issue. Ticking a box there makes the next run open a merge request
that adds the advisory.

Usage:
  python3 -I scripts/advisories/advisories.py --output FILE   (only write it)
  python3 -I scripts/advisories/advisories.py --publish       (in CI)

--publish needs PROJECT_ACCESS_TOKEN (scope api), CI_API_V4_URL and
CI_PROJECT_ID, and a Git checkout whose `origin` can be pushed to.
"""

import argparse
import functools
import json
import math
import os
import re
import subprocess
import sys
import time
import tomllib
import urllib.error
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass, field
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OSV = "https://api.osv.dev/v1"
ALPINE = "https://secdb.alpinelinux.org/edge/{}.json"
DEBIAN = "https://security-tracker.debian.org/tracker/data/json"
CVE = "https://cveawg.mitre.org/api/cve/{}"
KEV = (
    "https://www.cisa.gov/sites/default/files/feeds/"
    "known_exploited_vulnerabilities.json"
)
TITLE = "Security Advisories Dashboard"
LABELS = "Kind/Security,bot"
BRANCH = "advisory/"
SEVERITIES = ["critical", "high", "medium", "low"]
MAX_BODY = 950_000


def log(*message):
    print(*message, file=sys.stderr, flush=True)


# ── Network ──


def request(url, data=None, method=None, headers=None, missing_ok=False):
    """The JSON at `url`; None for a 404 when `missing_ok`."""
    body = json.dumps(data).encode() if data is not None else None
    headers = {
        "User-Agent": "zoidberg-advisories",
        "Content-Type": "application/json",
        **(headers or {}),
    }
    error = None
    for attempt in range(4):
        try:
            req = urllib.request.Request(url, body, headers, method=method)
            with urllib.request.urlopen(req, timeout=120) as response:
                return json.load(response)
        except urllib.error.HTTPError as e:
            if e.code == 404 and missing_ok:
                return None
            error = e
            if e.code not in (408, 429) and e.code < 500:
                break
        except (OSError, ValueError) as e:
            error = e
        time.sleep(3 * 2**attempt)
    raise RuntimeError(f"{method or 'GET'} {url.split('?')[0]}: {error}")


def each(function, items, workers=16):
    with ThreadPoolExecutor(workers) as pool:
        return list(pool.map(function, items))


# ── Versions ──


def compare(a, b):
    """-1, 0 or 1, comparing as Zoi does (rpmvercmp): 9.9p2 is after 9.9."""
    # 2026-12-14 and 20261214 are the same date.
    a, b = (re.sub(r"^(20\d\d)[-.](\d\d)[-.](\d\d)$", r"\1\2\3", v) for v in (a, b))
    # 2.1.13-stable is libevent's 2.1.13.
    a, b = (re.sub(r"[-._](stable|final|release)$", "", v, flags=re.I) for v in (a, b))
    a_parts, b_parts = (re.findall(r"~|\d+|[a-zA-Z]+", v) for v in (a, b))
    for i in range(max(len(a_parts), len(b_parts))):
        x = a_parts[i] if i < len(a_parts) else None
        y = b_parts[i] if i < len(b_parts) else None
        if x == y:
            continue
        if "~" in (x, y):
            return -1 if x == "~" else 1
        if x is None or y is None:
            return -1 if x is None else 1
        if x.isdigit() != y.isdigit():
            return 1 if x.isdigit() else -1
        if x.isdigit():
            x, y = int(x), int(y)
        if x != y:
            return 1 if x > y else -1
    return 0


def upstream(version):
    """A distribution's version without its epoch, revision and suffixes."""
    version = re.sub(r"^\d+:", "", version)
    version = re.sub(r"-[^-]*$", "", version)
    return re.sub(r"[+~.](dfsg|ds|repack|git|really|deb).*$", "", version)


def revision(version):
    match = re.search(r"-r?(\d+)", version)
    return int(match[1]) if match else 0


def in_range(version, affected):
    """Whether an advisory's `affected_range` has `version`."""
    for alternative in affected.split("||"):
        ok = True
        for operator, bound in re.findall(
            r"(<=|>=|!=|<|>|=|)\s*([^\s,<>=!]+)", alternative
        ):
            if bound == "*":
                continue
            # A bound's revision doesn't matter here.
            c = compare(version, re.sub(r"-\d+$", "", bound))
            ok &= {
                "<": c < 0,
                "<=": c <= 0,
                ">": c > 0,
                ">=": c >= 0,
                "!=": c != 0,
            }.get(operator, c == 0)
        if ok:
            return True
    return False


# ── Data ──


@dataclass
class Package:
    id: str  # @core/curl
    directory: str
    name: str
    version: str
    git: str | None
    upstream: dict  # nvchecker.toml's entry
    known: dict = field(default_factory=dict)  # CVE -> (file, advisory text)
    patched: set = field(default_factory=set)  # CVEs its recipe patches


@dataclass
class Finding:
    package: Package
    id: str  # CVE-2026-1234, or the database's own ID without one
    sources: dict = field(default_factory=dict)  # name -> URL
    fixed: str | None = None  # the first fixed upstream version
    denied: dict = field(default_factory=dict)  # databases that disagree
    patch: str | None = None  # a distribution that ships a patch for it
    record: dict = field(default_factory=dict)  # OSV's
    exploited: bool = False
    ranges: list = field(default_factory=list)

    @property
    def key(self):
        return f"{self.package.id}#{self.id}@{self.package.version}"

    def add(self, source, url, fixed=None):
        self.sources.setdefault(source, url)
        if fixed and compare(fixed, self.package.version) > 0:
            if not self.fixed or compare(fixed, self.fixed) < 0:
                self.fixed = fixed


def load_packages():
    """The registry's packages, from the index CI keeps."""
    packages = []
    with open(ROOT / "index/linux-amd64.jsonl", encoding="utf-8") as index:
        for line in index:
            record = json.loads(line)
            package = record.get("package")
            if not package:
                continue
            directory = Path(record["path"]).parent
            version = package.get("version") or (package.get("versions") or {}).get(
                "stable"
            )
            if not version or not (ROOT / directory).is_dir():
                continue
            packages.append(
                Package(
                    id=f"@{directory}",
                    directory=str(directory),
                    name=package["name"],
                    version=version,
                    git=package.get("git"),
                    upstream=load_upstream(ROOT / directory),
                )
            )
    for package in packages:
        scan_directory(package)
    return packages


def load_upstream(directory):
    path = directory / "nvchecker.toml"
    if not path.exists():
        return {}
    entries = tomllib.loads(path.read_text(encoding="utf-8"))
    return entries.get(directory.name) or next(iter(entries.values()), {})


def scan_directory(package):
    """Which vulnerabilities the recipe's files already deal with."""
    pattern = re.compile(r"CVE-\d{4}-\d{4,}|GHSA(?:-[0-9a-z]{4}){3}")
    for path in (ROOT / package.directory).rglob("*"):
        # Another package's directory can be below this one's.
        parents = path.relative_to(ROOT / package.directory).parents
        if not path.is_file() or any(
            p != Path(".") and list((ROOT / package.directory / p).glob("*.pkg.lua"))
            for p in parents
        ):
            continue
        if path.name.endswith(".sec.yaml"):
            text = path.read_text(encoding="utf-8")
            for cve in pattern.findall(text):
                package.known[cve] = (path.name, text)
        elif path.suffix in (".patch", ".diff"):
            head = path.name + path.read_text(encoding="utf-8", errors="replace")
            # Only what the patch says about itself, not what it changes.
            head = "\n".join(l for l in head.splitlines() if l[:1] not in "+-")
            package.patched.update(pattern.findall(head))
        elif path.name.endswith(".pkg.lua"):
            package.patched.update(
                pattern.findall(path.read_text(encoding="utf-8"))
            )


def names_of(package, config):
    """What the distributions may call the package."""
    parent = Path(package.directory).parent.name
    if package.id in config["unrelated"]["packages"] or parent == "python":
        return []  # Python packages are found on PyPI
    if parent == "perl":
        return [f"perl-{package.name}", f"lib{package.name}-perl"]
    return [package.name, *config["names"].get(package.name, [])]


# ── The databases ──


class Findings:
    def __init__(self):
        self.all = {}

    def get(self, package, cve):
        return self.all.setdefault(
            (package.id, package.version, cve), Finding(package, cve)
        )


def git_url(package):
    source = package.upstream.get("source")
    if source == "github":
        url = f"https://github.com/{package.upstream['github']}"
    elif source == "gitlab":
        host = package.upstream.get("host", "gitlab.com")
        url = f"https://{host}/{package.upstream['gitlab']}"
    elif source == "git":
        url = package.upstream["git"]
    else:
        url = package.git
    if not url or not url.startswith("http"):
        return None
    return url.rstrip("/").removesuffix(".git")


def osv_queries(package, config):
    source = package.upstream.get("source")
    for key, ecosystem in {
        "pypi": "PyPI",
        "cratesio": "crates.io",
        "npm": "npm",
        "hackage": "Hackage",
    }.items():
        if source == key:
            yield ecosystem, package.upstream[key], package.version
    if url := git_url(package):
        yield "GIT", url, package.version
    for name in names_of(package, config):
        yield "Wolfi", name, f"{package.version}-r0"
        yield "openSUSE:Tumbleweed", name, f"{package.version}-0"


def check_osv(packages, config, findings):
    queries = [(p, *q) for p in packages for q in osv_queries(p, config)]
    hits = []
    pending = [(query, None) for query in queries]
    while pending:
        batches = [pending[i : i + 500] for i in range(0, len(pending), 500)]
        pending = []
        for batch, answer in zip(batches, each(osv_batch, batches, 4)):
            for (query, _), result in zip(batch, answer["results"]):
                hits += [(query, v["id"]) for v in result.get("vulns") or []]
                if token := result.get("next_page_token"):
                    pending.append((query, token))
    ids = sorted({vuln for _, vuln in hits})
    log(f"OSV: {len(queries)} queries, {len(hits)} matches, {len(ids)} records")
    records = dict(zip(ids, each(osv_record, ids)))
    for (package, ecosystem, name, _), vuln in hits:
        record = records.get(vuln)
        if not record or record.get("withdrawn"):
            continue
        source = {"GIT": "OSV"}.get(ecosystem, ecosystem.split(":")[0])
        fixed, ranges = osv_ranges(record, ecosystem, name, package.version)
        url = f"https://osv.dev/vulnerability/{vuln}"
        distribution = ecosystem in ("Wolfi", "openSUSE:Tumbleweed")
        # Their "<2.4-3" with our 2.4 is a patch to 2.4; "<2.3-3" is not ours
        # (the database compares versions differently).
        ends = [upstream(e) for t in ranges for e in re.findall(r"<\s*([^\s,<=]+)", t)]
        older = ends and all(compare(end, package.version) < 0 for end in ends)
        for cve in cves_of(record):
            finding = findings.get(package, cve)
            if distribution and older:
                finding.denied[source] = url
                continue
            finding.add(source, url, fixed)
            if not distribution:
                finding.ranges = finding.ranges or ranges
                finding.record = finding.record or record
            elif fixed is None:
                # Fixed in a rebuild of the version we have.
                finding.patch = finding.patch or source


def osv_batch(batch):
    return request(
        f"{OSV}/querybatch",
        {
            "queries": [
                {
                    "package": {"ecosystem": ecosystem, "name": name},
                    "version": version,
                    **({"page_token": token} if token else {}),
                }
                for (_, ecosystem, name, version), token in batch
            ]
        },
    )


@functools.lru_cache(maxsize=None)
def osv_record(vuln):
    try:
        url = f"{OSV}/vulns/{urllib.parse.quote(vuln)}"
        return request(url, missing_ok=True)
    except RuntimeError as e:
        log(f"warning: {e}")
        return None


def cves_of(record):
    """The vulnerabilities a record is about, as CVE IDs when they have one."""
    ids = [record["id"], *record.get("aliases", []), *record.get("upstream", [])]
    cves = sorted({i for i in ids if re.fullmatch(r"CVE-\d{4}-\d{4,}", i)})
    ghsa = [i for i in ids if i.startswith("GHSA-")]
    return cves or ghsa[:1] or [record["id"]]


def osv_ranges(record, ecosystem, name, version):
    """The first fixed version, and all affected ranges as text."""
    fixed, ranges = None, []
    for affected in record.get("affected", []):
        package = affected.get("package") or {}
        if ecosystem == "GIT":
            sources = [
                r.get("database_specific", {}).get("extracted_events", [])
                for r in affected.get("ranges", [])
                if git_same(r.get("repo"), name)
            ]
            spans = [e.get("range", []) for s in sources for e in s if "range" in e]
            if not spans:
                spans = [s for s in sources if s and "range" not in s[0]]
        elif (package.get("name") or "").lower() == name.lower() and package.get(
            "ecosystem", ""
        ).startswith(ecosystem):
            spans = [
                r.get("events", [])
                for r in affected.get("ranges", [])
                if r["type"] != "GIT"
            ]
            # openSUSE gives the highest version of a source package's
            # binaries, which can be another library's (readline's for bash).
            for binaries in (affected.get("ecosystem_specific") or {}).get(
                "binaries", []
            ):
                if own := binaries.get(name):
                    spans = [[{"introduced": "0"}, {"fixed": own}]]
        else:
            continue
        for span in spans:
            for text, end in read_events(span):
                if text not in ranges:
                    ranges.append(text)
                end = upstream(f"{end}-0" if "-" not in end else end) if end else None
                if end and compare(end, version) > 0 and in_range(version, text):
                    fixed = end if not fixed or compare(end, fixed) < 0 else fixed
    return fixed, ranges


def git_same(a, b):
    return (a or "").rstrip("/").removesuffix(".git").lower() == b.lower()


def read_events(events):
    """OSV's introduced/fixed events as (range, fixed version)."""
    start = None
    for event in events:
        if "introduced" in event:
            start = event["introduced"]
        end = event.get("fixed")
        last = event.get("last_affected")
        if start is None or not (end or last):
            continue
        lower = "" if start in ("0", "") else f">={start}, "
        yield f"{lower}<{end}" if end else f"{lower}<={last}", end
        start = None
    if start not in (None, "0", ""):
        yield f">={start}", None


def check_alpine(packages, config, findings):
    fixes = {}
    for repo in ("main", "community"):
        for entry in request(ALPINE.format(repo))["packages"]:
            fixes[entry["pkg"]["name"]] = entry["pkg"].get("secfixes") or {}
    for package in packages:
        for name in names_of(package, config):
            for fixed, cves in fixes.get(name, {}).items():
                for cve in re.findall(r"CVE-\d{4}-\d{4,}", " ".join(cves or [])):
                    note_fix(
                        findings,
                        package,
                        cve,
                        "Alpine",
                        f"https://security.alpinelinux.org/vuln/{cve}",
                        fixed,
                    )


def check_debian(packages, config, findings):
    tracker = request(DEBIAN)
    for package in packages:
        for name in names_of(package, config):
            for cve, entry in tracker.get(name, {}).items():
                sid = entry["releases"].get("sid")
                if not sid or not cve.startswith("CVE-"):
                    continue
                url = f"https://security-tracker.debian.org/tracker/{cve}"
                if sid["status"] == "resolved":
                    fixed = sid.get("fixed_version", "0")
                    note_fix(findings, package, cve, "Debian", url, fixed)
                elif (
                    sid["status"] == "open"
                    and sid.get("urgency") != "unimportant"
                    # An older version there says nothing about ours.
                    and compare(
                        upstream(sid["repositories"].get("sid", "0")), package.version
                    )
                    >= 0
                ):
                    finding = findings.get(package, cve)
                    finding.add("Debian", url)
                    finding.record.setdefault("details", entry.get("description", ""))


def note_fix(findings, package, cve, source, url, fixed):
    """A distribution fixed `cve` in its version `fixed` ("0": never had it)."""
    clean = upstream(fixed) if fixed != "0" else "0"
    order = compare(clean, package.version)
    if order > 0:
        findings.get(package, cve).add(source, url, clean)
    elif order == 0 and revision(fixed) > 1:
        finding = findings.get(package, cve)
        finding.add(source, url)
        finding.patch = finding.patch or source
    else:
        finding = findings.get(package, cve)
        finding.denied[source] = url


def enrich(findings):
    """Adds the CVE records (description, severity, affected ranges)."""
    if not findings:
        return
    cves = sorted({f.id for f in findings if f.id.startswith("CVE-")})
    log(f"{len(findings)} findings, {len(cves)} CVEs")
    records = dict(zip(cves, each(osv_record, cves)))
    exploited = {v["cveID"] for v in request(KEV)["vulnerabilities"]}
    for finding in findings:
        finding.exploited = finding.id in exploited
        record = records.get(finding.id)
        if not record:
            continue
        previous = finding.record
        finding.record = {
            **record,
            "summary": previous.get("summary") or record.get("summary"),
            "details": record.get("details") or previous.get("details"),
            "database_specific": previous.get("database_specific")
            or record.get("database_specific"),
        }
        if url := git_url(finding.package):
            fixed, ranges = osv_ranges(record, "GIT", url, finding.package.version)
            finding.ranges = finding.ranges or ranges
            if fixed and not finding.fixed:
                finding.fixed = fixed
    # OSV has no severity name for a CVSS 4 vector, and lacks some records.
    bare = [
        f
        for f in findings
        if f.id.startswith("CVE-")
        and not (severity_of(f.record)[0] and f.record.get("details"))
    ]
    log(f"{len(bare)} without a severity or description")
    official = dict(
        zip([f.id for f in bare], each(cve_record, [f.id for f in bare], 8))
    )
    for finding in bare:
        severity, details, title = official[finding.id]
        record = finding.record
        if severity and not severity_of(record)[0]:
            record["database_specific"] = {"severity": severity}
        record["details"] = record.get("details") or details
        record["summary"] = record.get("summary") or title


@functools.lru_cache(maxsize=None)
def cve_record(cve):
    """(severity, description, title) from CVE.org, each may be None."""
    try:
        # CVE.org doesn't have it yet when only a distribution published it.
        containers = (request(CVE.format(cve), missing_ok=True) or {}).get("containers")
    except RuntimeError as e:
        log(f"warning: {cve} at CVE.org: {e!r}")
        containers = None
    if not containers:
        return None, None, None
    severity = details = None
    title = containers.get("cna", {}).get("title")
    for container in [containers.get("cna", {}), *containers.get("adp", [])]:
        for metric in container.get("metrics") or []:
            for name, score in metric.items():
                if name.startswith("cvssV") and isinstance(score, dict):
                    severity = severity or score.get("baseSeverity")
        for text in container.get("descriptions") or []:
            if text.get("lang", "").startswith("en"):
                details = details or text.get("value")
    return severity, details, title


# ── Severity ──


def cvss3(vector):
    """The base score of a CVSS 3 vector."""
    m = dict(p.split(":", 1) for p in vector.split("/")[1:])
    changed = m["S"] == "C"
    impact = 1 - math.prod(
        1 - {"H": 0.56, "L": 0.22, "N": 0}[m[k]] for k in ("C", "I", "A")
    )
    if changed:
        impact = 7.52 * (impact - 0.029) - 3.25 * (impact - 0.02) ** 15
    else:
        impact *= 6.42
    if impact <= 0:
        return 0.0
    privileges = {"N": 0.85, "L": 0.68 if changed else 0.62, "H": 0.5 if changed else 0.27}
    exploitability = (
        8.22
        * {"N": 0.85, "A": 0.62, "L": 0.55, "P": 0.2}[m["AV"]]
        * {"L": 0.77, "H": 0.44}[m["AC"]]
        * privileges[m["PR"]]
        * {"N": 0.85, "R": 0.62}[m["UI"]]
    )
    score = min((1.08 if changed else 1) * (impact + exploitability), 10)
    return math.ceil(round(score * 10, 4)) / 10


def severity_of(record):
    """(severity or None, CVSS vector or None)."""
    vectors = {s["type"]: s["score"] for s in record.get("severity") or []}
    vector = vectors.get("CVSS_V3")
    named = str((record.get("database_specific") or {}).get("severity", "")).lower()
    named = {"moderate": "medium", "important": "high"}.get(named, named)
    if vector:
        try:
            score = cvss3(vector)
        except (KeyError, ValueError):
            score = None
        if score is not None:
            for limit, name in ((9, "critical"), (7, "high"), (4, "medium")):
                if score >= limit:
                    return name, vector
            return "low", vector
    vector = vector or vectors.get("CVSS_V4")
    return (named if named in SEVERITIES else None), vector


# ── Texts ──


def one_line(text, limit):
    text = re.sub(r"\s+", " ", text or "").strip()
    return text if len(text) <= limit else text[: limit - 1].rsplit(" ", 1)[0] + "…"


def summary_of(finding):
    record = finding.record
    sentences = re.split(r"(?<=[\w)\"'])\.\s", one_line(record.get("details"), 2000))
    # "Vim is an open source text editor." says nothing about the problem.
    if len(sentences) > 1 and re.match(r"[\w. -]{1,40} is an? ", sentences[0]):
        sentences = sentences[1:]
    text = record.get("summary") or sentences[0]
    return one_line(text, 140) or f"{finding.id} in {finding.package.name}"


def quote(text):
    """Foreign text for the issue: no markup, mentions or references."""
    text = text.replace("&", "&amp;").replace("<", "&lt;").replace("`", "'")
    text = re.sub(r"([\[\]*_~\\|])", r"\\\1", text)
    return re.sub(r"([@#!$%])(?=\w)", "\\1\u200b", text)


def affected_range(finding):
    version = finding.package.version
    valid = [
        r
        for r in finding.ranges
        if re.fullmatch(r"[<>=]+[\w.+~-]*\d[\w.+~-]*(, <=?[\w.+~-]*\d[\w.+~-]*)?", r)
    ]
    joined = " || ".join(valid)
    if joined and in_range(version, joined):
        return joined
    return f"<{finding.fixed}" if finding.fixed else f"<={version}"


def advisory_yaml(finding, year):
    severity, vector = severity_of(finding.record)
    string = functools.partial(json.dumps, ensure_ascii=False)
    details = finding.record.get("details") or summary_of(finding)
    # YAML allows no control characters.
    details = re.sub(r"[^\S\n]+", " ", details.replace("\r", ""))
    details = "".join(c for c in details if c == "\n" or c.isprintable()).strip()
    details = re.sub(r"\n{3,}", "\n\n", details)[:3000].strip()
    references = [f"https://nvd.nist.gov/vuln/detail/{finding.id}"]
    if not finding.id.startswith("CVE-"):
        references = [f"https://osv.dev/vulnerability/{finding.id}"]
    for reference in finding.record.get("references") or []:
        kind, url = reference.get("type"), reference.get("url", "")
        if kind in ("ADVISORY", "FIX") and url.startswith("https://"):
            references.append(url)
    lines = [
        f"id: ZSA-{year}-TEMP",
        f"package: {string(finding.package.name)}",
        f"summary: {string(summary_of(finding))}",
        f"severity: {severity or 'medium'}",
        *([f"cvss: {string(vector)}"] if vector else []),
        f"affected_range: {string(affected_range(finding))}",
        *([f"fixed_in: {string(finding.fixed)}"] if finding.fixed else []),
        "description: |-",
        *(f"  {line.strip()}".rstrip() for line in details.splitlines()),
        "references:",
        *(f"  - {string(url)}" for url in list(dict.fromkeys(references))[:8]),
    ]
    return "\n".join(lines) + "\n"


def item(finding, note="", ticked=False):
    """One advisory's line in the dashboard, with its details folded."""
    url = f"https://nvd.nist.gov/vuln/detail/{finding.id}"
    if not finding.id.startswith("CVE-"):
        url = f"https://osv.dev/vulnerability/{finding.id}"
    if finding.fixed:
        fix = f"fixed in **{quote(finding.fixed)}**"
    elif finding.patch:
        fix = f"{finding.patch} has a patch"
    else:
        fix = "no fix known"
    exploited = " **Exploited in the wild.**" if finding.exploited else ""
    sources = ", ".join(f"[{n}]({u})" for n, u in finding.sources.items())
    denied = ", ".join(f"[{n}]({u})" for n, u in finding.denied.items())
    details = quote(one_line(finding.record.get("details"), 1200))
    lines = [
        f"- [{'x' if ticked else ' '}] <!-- advisory={finding.key} -->"
        f"[{finding.id}]({url}): {quote(summary_of(finding))} "
        f"({fix}){exploited}{note}",
        "",
        "  <details><summary>Details</summary>",
        "",
        *([f"  {details}", ""] if details else []),
        f"  Found in: {sources}" + (f". Probably not affected, says: {denied}" if denied else ""),
        "",
        f"  Affected: `{affected_range(finding)}`",
        "",
        "  </details>",
        "",
    ]
    return "\n".join(lines)


def severity_name(finding):
    return severity_of(finding.record)[0] or "not rated"


def rank(finding):
    return (
        not finding.exploited,
        [*SEVERITIES, "not rated"].index(severity_name(finding)),
        finding.id,
    )


def by_package(findings, ticked=frozenset(), all_box=True):
    groups = {}
    for finding in findings:
        groups.setdefault((finding.package.id, finding.package.version), []).append(
            finding
        )
    parts = []
    for (package, version), group in sorted(
        groups.items(), key=lambda g: (min(map(rank, g[1]))[:2], g[0])
    ):
        parts.append(f"### {package} {quote(version)}\n")
        if all_box and len(group) > 1:
            parts.append(
                f"- [ ] <!-- advisories={package}@{version} -->"
                f"**Add all {len(group)} in one merge request**\n"
            )
        for finding in sorted(group, key=rank):
            parts.append(
                item(finding, f" _{severity_name(finding)}_", finding.key in ticked)
            )
    return "\n".join(parts)


def dashboard(state, ticked=frozenset()):
    """The issue's text."""
    now = datetime.now(timezone.utc)
    counts = {s: 0 for s in [*SEVERITIES, "not rated"]}
    for finding in state["new"]:
        counts[severity_name(finding)] += 1
    total = ", ".join(f"{n} {s}" for s, n in counts.items() if n) or "none"
    parts = [
        f"Security advisories about the versions of Zoidberg's packages that have "
        f"no advisory here yet. Checked on {now:%Y-%m-%d}: {state['packages']} "
        f"packages, **{total}**.\n",
        "Tick a box to get a merge request that adds the advisory; it is opened "
        "at the next run of the scheduled job. Close that merge request to ignore "
        "the advisory.\n",
    ]
    if state["failed"]:
        parts.append(
            f"> **Not checked this time:** {', '.join(state['failed'])}. "
            "Their advisories may be missing below.\n"
        )
    if state["open"]:
        parts.append("## Merge requests\n")
        parts += [f"- {mr['title']} (!{mr['iid']})" for mr in state["open"]]
        parts.append("")
    sections = [
        ("new", "New advisories", "", True),
        (
            "outdated",
            "Advisories to extend",
            "Zoidberg has an advisory, but its `affected_range` leaves out the "
            "current version, which the databases say is affected.",
            False,
        ),
        (
            "updated",
            "Fixed by an update",
            "An update of the package fixed these. An advisory still tells people "
            "who have the older version.",
            True,
        ),
        (
            "ignored",
            "Ignored",
            "Their merge request was closed. Tick a box to open a new one.",
            False,
        ),
        (
            "disputed",
            "Probably not affected",
            "One database lists the version as affected, another says that it is "
            "fixed or was never affected.",
            False,
        ),
    ]
    for key, title, text, all_box in sections:
        findings = state[key]
        if not findings:
            continue
        body = by_package(findings, ticked, all_box)
        if key in ("ignored", "disputed"):
            body = (
                f"<details><summary>{len(findings)} advisories</summary>\n\n"
                f"{body}\n\n</details>\n"
            )
        parts.append(f"## {title}\n\n{text}\n\n{body}" if text else f"## {title}\n\n{body}")
    if not state["new"]:
        parts.append("There are no new advisories.\n")
    parts.append(
        "---\n\nWritten by `scripts/advisories/advisories.py`. The boxes are the "
        "only part to change by hand: everything else is replaced at the next run."
    )
    body = "\n".join(parts)
    if len(body) > MAX_BODY:
        # Without the details everything fits.
        body = re.sub(
            r"\n  <details><summary>Details</summary>.*?  </details>\n",
            "",
            body,
            flags=re.S,
        )
    return body[:MAX_BODY]


# ── GitLab ──


class GitLab:
    def __init__(self):
        self.url = f"{os.environ['CI_API_V4_URL']}/projects/{os.environ['CI_PROJECT_ID']}"
        self.headers = {"PRIVATE-TOKEN": os.environ["PROJECT_ACCESS_TOKEN"]}
        self.main = os.environ.get("CI_DEFAULT_BRANCH", "main")

    def call(self, path, data=None, method=None):
        return request(f"{self.url}/{path}", data, method, self.headers)

    def pages(self, path):
        page = 1
        while rows := self.call(f"{path}&per_page=100&page={page}"):
            yield from rows
            if len(rows) < 100:
                return
            page += 1

    def issue(self):
        """The dashboard, but only one made by this job's own user."""
        me = request(f"{os.environ['CI_API_V4_URL']}/user", headers=self.headers)
        search = urllib.parse.quote(TITLE)
        for issue in self.pages(f"issues?state=opened&in=title&search={search}"):
            if issue["title"] == TITLE and issue["author"]["id"] == me["id"]:
                return issue
        return None

    def merge_requests(self):
        """This job's merge requests, newest first."""
        label = urllib.parse.quote("Kind/Security")
        return [
            mr
            for mr in self.pages(f"merge_requests?state=all&labels={label}")
            if mr["source_branch"].startswith(BRANCH)
            and mr["source_project_id"] == mr["target_project_id"]
        ]


def ticks(body):
    """Which advisories, and which packages, have a ticked box."""
    single = re.findall(r"^\s*- \[[xX]\] <!-- advisory=(\S+) -->", body, re.M)
    packages = re.findall(r"^\s*- \[[xX]\] <!-- advisories=(\S+) -->", body, re.M)
    return set(single), set(packages)


def git(*command):
    result = subprocess.run(
        ["git", *command], cwd=ROOT, text=True, capture_output=True, check=False
    )
    if result.returncode:
        raise RuntimeError(f"git {command[0]}: {result.stderr.strip()[-500:]}")
    return result.stdout


def open_merge_request(gitlab, findings, whole_package):
    """Pushes the advisories to a branch and opens a merge request."""
    package = findings[0].package
    name = package.directory if whole_package else f"{package.directory}-{findings[0].id}"
    branch = BRANCH + re.sub(r"[^a-z0-9]+", "-", name.lower())
    year = datetime.now(timezone.utc).year
    git("checkout", "-q", "-f", "-B", branch, f"origin/{gitlab.main}")
    for finding in findings:
        # Zoidberg's CI gives it its ID (and name) on main.
        path = f"{package.directory}/ZSA-{year}-{finding.id}-TEMP.sec.yaml"
        (ROOT / path).write_text(advisory_yaml(finding, year), encoding="utf-8")
        subprocess.run(
            ["zoi", "helper", "validate", path],
            cwd=ROOT,
            check=True,
            stdin=subprocess.DEVNULL,
        )
        git("add", "--", path)
    what = findings[0].id if len(findings) == 1 else f"{len(findings)} advisories"
    title = f"Security({package.name}): Add {what}"
    git("commit", "-q", "-S", "-m", title)
    # Only this job writes these branches. Nothing to build or test in CI.
    git("push", "-q", "-f", "-o", "ci.skip", "origin", f"HEAD:refs/heads/{branch}")
    unrated = [f.id for f in findings if not severity_of(f.record)[0]]
    description = [
        f"Adds what is known about `{package.id}` {package.version}:\n",
        *(
            f"- <!-- advisory={f.key} -->[{f.id}](https://osv.dev/vulnerability/{f.id}): "
            f"{quote(summary_of(f))}. Affected: `{affected_range(f)}`, fixed in: "
            f"{f'`{f.fixed}`' if f.fixed else 'not known'}."
            for f in findings
        ),
        "\nPlease check that the affected versions are right, and that Zoidberg's "
        "build has the affected part. The ID is assigned after the merge.",
    ]
    if unrated:
        description.append(
            f"\n**No severity is published for {', '.join(unrated)}**: it says "
            "`medium` until you set it."
        )
    severity = min(map(rank, findings))[1]
    labels = LABELS
    if severity < len(SEVERITIES):
        labels += f",Priority::{SEVERITIES[severity].capitalize()}"
    merge_request = gitlab.call(
        "merge_requests",
        {
            "source_branch": branch,
            "target_branch": gitlab.main,
            "title": title,
            "description": "\n".join(description),
            "labels": labels,
            "remove_source_branch": True,
        },
    )
    log(f"opened {merge_request['web_url']}")
    return merge_request


# ── Main ──


def check(packages, config):
    """All findings, and the databases that could not be read."""
    findings, failed = Findings(), []
    for name, function in (
        ("OSV", check_osv),
        ("Alpine", check_alpine),
        ("Debian", check_debian),
    ):
        try:
            function(packages, config, findings)
        except (RuntimeError, KeyError, TypeError) as e:
            log(f"warning: {name} was not checked: {e!r}")
            failed.append(name)
    # What no database calls affected is only a denial.
    found = [f for f in findings.all.values() if f.sources]
    try:
        enrich(found)
        for finding in found:
            finding.denied.update(doubts(finding, config))
    except (RuntimeError, KeyError) as e:
        log(f"warning: {e}")
        failed.append("CISA")
    return found, failed


def sort_findings(found, config, requests, older):
    """Puts each finding in its section of the dashboard."""
    state = {k: [] for k in ("new", "outdated", "updated", "ignored", "disputed")}
    status = {}
    for mr in reversed(requests):
        for key in re.findall(r"<!-- advisory=(\S+) -->", mr["description"] or ""):
            status[key.rsplit("@", 1)[0]] = mr["state"]
    for finding in found:
        package = finding.package
        if finding.id in config["ignored"].get(package.id, {}):
            continue
        ids = {finding.id, *finding.record.get("aliases", [])}
        known = next((package.known[i] for i in ids if i in package.known), None)
        if known:
            match = re.search(r"^affected_range:\s*(.+)$", known[1], re.M)
            text = match[1].strip().strip("'\"") if match else "*"
            if not in_range(package.version, text) and not older:
                state["outdated"].append(finding)
            continue
        if ids & package.patched:
            continue
        opened = status.get(finding.key.rsplit("@", 1)[0])
        if opened in ("opened", "merged", "locked"):
            continue
        if opened == "closed":
            state["ignored"].append(finding)
        elif finding.denied:
            state["disputed"].append(finding)
        else:
            state["updated" if older else "new"].append(finding)
    return state


def doubts(finding, config):
    """Reasons to think that the version we have is not affected."""
    package, reasons = finding.package, {}
    url = f"https://nvd.nist.gov/vuln/detail/{finding.id}"
    if not finding.id.startswith("CVE-"):
        if finding.id.startswith("OSV-") and not finding.fixed:
            url = f"https://osv.dev/vulnerability/{finding.id}"
            reasons["found by a fuzzer, without a CVE"] = url
        return reasons
    if finding.fixed:
        return reasons
    text = " ".join(
        one_line(finding.record.get(k), 600) for k in ("summary", "details")
    )
    names = "|".join(re.escape(n) for n in [package.name, *names_of(package, config)])
    bounds = re.findall(
        rf"\b(?:lib)?(?:{names})\b[^.;]{{0,40}}?"
        r"(before|prior to|through|thru|up to|<=|<)\s+(?:version\s+)?v?(\d+(?:\.\w+)+)",
        text,
        re.I,
    )
    if bounds and all(
        compare(package.version, bound)
        >= (0 if word.lower() in ("before", "prior to", "<") else 1)
        for word, bound in bounds
    ):
        reasons["its description"] = url
    year = int(finding.id.split("-")[1])
    if set(finding.sources) == {"openSUSE"} and year < time.gmtime().tm_year - 5:
        reasons["its age (only openSUSE lists it)"] = url
    return reasons


def older_packages(body, packages):
    """Versions the dashboard listed that the registry has updated since."""
    current = {p.id: p for p in packages}
    versions = set(re.findall(r"<!-- advisory=(@\S+?)#\S+?@(\S+) -->", body))
    result = []
    for package_id, version in sorted(versions):
        package = current.get(package_id)
        if package and compare(version, package.version) < 0:
            result.append(Package(**{**vars(package), "version": version}))
    return result


def main():
    parser = argparse.ArgumentParser()
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--output", type=Path)
    group.add_argument("--publish", action="store_true")
    parser.add_argument("--only", nargs="*", help="package IDs (for testing)")
    options = parser.parse_args()
    config = tomllib.loads(
        Path(__file__).with_name("names.toml").read_text(encoding="utf-8")
    )
    packages = load_packages()
    if options.only:
        packages = [p for p in packages if p.id in options.only]
    log(f"{len(packages)} packages")

    gitlab = GitLab() if options.publish else None
    issue = gitlab.issue() if gitlab else None
    requests = gitlab.merge_requests() if gitlab else []
    body = (issue or {}).get("description") or ""

    found, failed = check(packages, config)
    state = sort_findings(found, config, requests, older=False)
    if older := older_packages(body, packages):
        current = {(f.package.id, f.id) for f in found}
        gone, more = check(older, config)
        failed += more
        gone = [f for f in gone if (f.package.id, f.id) not in current]
        old = sort_findings(gone, config, requests, older=True)
        state["updated"] = old["updated"]
        state["ignored"] += old["ignored"]
    state["packages"] = len(packages)
    state["failed"] = sorted(set(failed))
    state["open"] = [mr for mr in requests if mr["state"] == "opened"]
    log(", ".join(f"{k}: {len(v)}" for k, v in state.items() if isinstance(v, list)))
    if len(failed) >= 3:
        sys.exit("no database could be read")

    if not options.publish:
        options.output.write_text(dashboard(state), encoding="utf-8")
        return

    failures = publish(gitlab, issue, body, state)
    if failures:
        sys.exit("\n".join(failures))


def publish(gitlab, issue, body, state):
    """Opens the merge requests that were asked for and updates the issue."""
    sections = ("new", "updated", "ignored", "disputed")
    single, whole = ticks(body)
    failures, waiting = [], set()
    jobs = []
    for package in sorted(whole):
        group = [
            f
            for k in ("new", "updated")
            for f in state[k]
            if f"{f.package.id}@{f.package.version}" == package
        ]
        if group:
            jobs.append((group, len(group) > 1))
            single -= {f.key for f in group}
    jobs += [([f], False) for k in sections for f in state[k] if f.key in single]
    for findings, whole_package in jobs:
        try:
            mr = open_merge_request(gitlab, findings, whole_package)
        except (RuntimeError, OSError, subprocess.CalledProcessError) as e:
            # Its boxes stay ticked for the next run.
            failures.append(f"{findings[0].package.id}: {e}")
            waiting |= {f.key for f in findings}
            continue
        state["open"].insert(0, mr)
        done = {f.key for f in findings}
        for key in sections:
            state[key] = [f for f in state[key] if f.key not in done]

    # A box ticked while this ran is kept for the next run.
    if issue:
        latest = gitlab.call(f"issues/{issue['iid']}")["description"] or ""
        waiting |= ticks(latest)[0] - ticks(body)[0]
        new_whole = ticks(latest)[1] - ticks(body)[1]
    else:
        new_whole = set()
    text = dashboard(state, waiting)
    for package in new_whole:
        box = f"<!-- advisories={package} -->"
        text = text.replace(f"- [ ] {box}", f"- [x] {box}")
    if not issue:
        data = {
            "title": TITLE,
            "description": text,
            "labels": LABELS,
            # Only the project's members see it.
            "confidential": True,
        }
        issue = gitlab.call("issues", data)
    elif issue["description"] != text:
        gitlab.call(f"issues/{issue['iid']}", {"description": text}, "PUT")
    log(f"dashboard: {issue['web_url']}")
    return failures


if __name__ == "__main__":
    main()
