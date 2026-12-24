#!/usr/bin/env python3
"""Look for security advisories about the packages in this registry.

Every package's current version is checked against:
  - OSV.dev: the upstream Git repository, PyPI, crates.io, npm and Hackage,
    and the advisories of openSUSE Tumbleweed and Wolfi;
  - Alpine Linux's and Debian's security trackers;
  - kernel.org's CVE records, for the kernel;
  - CVE.org and Red Hat, for the severity and description others lack;
  - EPSS, how likely an attack is in the next 30 days;
  - CISA's list of vulnerabilities known to be exploited.

What Zoidberg has no `.sec.yaml` for is listed in the "Security Advisories
Dashboard" issue. Its boxes make the next run open a merge request (with the
advisory, or an update), open an issue, or remember a decision. The issue ends
with a comment holding the same as JSON: this job's memory, and what the
website's advisory search reads.

Usage:
  python3 -I scripts/advisories/advisories.py --output FILE   (only write it)
  python3 -I scripts/advisories/advisories.py --publish       (in CI)

--publish needs PROJECT_ACCESS_TOKEN (scope api), CI_API_V4_URL and
CI_PROJECT_ID, and a Git checkout whose `origin` can be pushed to.
"""

import argparse
import functools
import hashlib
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
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OSV = "https://api.osv.dev/v1"
ALPINE = "https://secdb.alpinelinux.org/edge/{}.json"
DEBIAN = "https://security-tracker.debian.org/tracker/data/json"
CVE = "https://cveawg.mitre.org/api/cve/{}"
KERNEL = (
    "https://git.kernel.org/pub/scm/linux/security/vulns.git/tree/"
    "cve/published/{}/{}.json"
)
REDHAT = "https://access.redhat.com/hydra/rest/securitydata/cve.json"
EPSS = "https://api.first.org/data/v1/epss"
KEV = (
    "https://www.cisa.gov/sites/default/files/feeds/"
    "known_exploited_vulnerabilities.json"
)
TITLE = "Security Advisories Dashboard"
LABELS = "Kind/Security,bot"
BRANCH = "advisory/"
SEVERITIES = ["critical", "high", "medium", "low"]
SEVERITY_NAMES = {"moderate": "medium", "important": "high"}
MAX_BODY = 950_000
OVERVIEW = 25  # packages in the first table
RECENT = 7  # days that "The last days" goes back
LATER = 30  # days that "later" hides something
MAX_LISTED = 50  # advisories that a merge request names
MAX_SOURCE = 1 << 30  # bytes of a source to hash
# Where the distributions keep their patches.
PATCHES = {
    "openSUSE": "https://build.opensuse.org/package/show/openSUSE:Factory/{}",
    "Wolfi": "https://github.com/wolfi-dev/os/tree/main/{}",
    "Alpine": "https://pkgs.alpinelinux.org/packages?name={}&branch=edge",
    "Debian": "https://sources.debian.org/patches/{}/",
}
LIKELY = 0.05  # an EPSS score that deserves attention without a severity
# What can be decided about an advisory: the box's text, and how it is listed.
DECISIONS = {
    "not-built": (
        "Not affected: Zoidberg's build doesn't have the affected part",
        "not affected, the affected part isn't built",
    ),
    "not-ours": (
        "Not affected: it is about another program",
        "not affected, about another program",
    ),
    "wont-fix": (
        "Won't fix: the risk is too small (comes back if it is exploited)",
        "won't fix, the risk is too small",
    ),
    "later": (
        f"Remind me in {LATER} days, or once there is a fix or an attack",
        "later",
    ),
}
SECTIONS = (
    "new",
    "outdated",
    "updated",
    "disputed",
    "ignored",  # its merge request was closed
    "decided",
    "requested",  # its merge request is open
)
ACTIONS = ("advisory", "advisories", "update", "patch", "undo", *DECISIONS)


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
    earlier: str | None = None  # the release of our series that fixed it
    denied: dict = field(default_factory=dict)  # databases that disagree
    same_version: dict = field(default_factory=dict)  # who fixed our version
    patches: dict = field(default_factory=dict)  # distribution -> its package
    record: dict = field(default_factory=dict)  # OSV's
    confirmed: bool = False  # the official record lists our version
    exploited: bool = False
    epss: float | None = None  # how likely an attack is in the next 30 days
    redhat: str | None = None  # Red Hat's own severity
    since: str = ""  # when the dashboard first listed it ("": from the start)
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
    try:
        entries = tomllib.loads(path.read_text(encoding="utf-8"))
    except tomllib.TOMLDecodeError as error:
        # One bad file must not stop the check of every other package.
        log(f"{path.relative_to(ROOT)}: {error}")
        return {}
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
                finding.patches.setdefault(source, name)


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
                        ("Alpine", name),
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
                    note_fix(findings, package, cve, ("Debian", name), url, fixed)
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


def note_fix(findings, package, cve, distribution, url, fixed):
    """A distribution fixed `cve` in its version `fixed` ("0": never had it)."""
    source, name = distribution
    clean = upstream(fixed) if fixed != "0" else "0"
    order = compare(clean, package.version)
    if Path(package.directory).parent.name == "perl" and same_decimal(
        clean, package.version
    ):
        order = 0
    if order > 0:
        findings.get(package, cve).add(source, url, clean)
    elif order == 0 and revision(fixed) > 1:
        finding = findings.get(package, cve)
        finding.add(source, url)
        finding.patches.setdefault(source, name)
    else:
        finding = findings.get(package, cve)
        finding.denied[source] = url
        if order == 0:
            # Fixed in its first build of our version: perhaps by a patch.
            finding.same_version[source] = name
        series = package.version.split(".")[:2]
        if clean.split(".")[:2] == series and (
            not finding.earlier or compare(clean, finding.earlier) > 0
        ):
            finding.earlier = clean


def fixed_before(ranges, version):
    """The last release up to `version` that ended one of the ranges."""
    ends = [end for r in ranges for end in re.findall(r"<([^\s,<=]+)", r)]
    ends = [end for end in ends if compare(end, version) <= 0]
    return max(ends, key=functools.cmp_to_key(compare), default=None)


def same_decimal(a, b):
    """Perl versions are decimals: 2.3800 is 2.38."""
    decimal = r"\d+\.\d+"
    return all(re.fullmatch(decimal, v) for v in (a, b)) and float(a) == float(b)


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
            version = finding.package.version
            if ranges and not any(in_range(version, r) for r in ranges):
                # The project fixed it in a release before ours, perhaps in
                # its older series only: a distribution's 4.0.10 can be our
                # series' 3.4.12.
                finding.denied.setdefault("OSV", f"https://osv.dev/vulnerability/{finding.id}")
                finding.ranges = ranges
                finding.fixed = fixed_before(ranges, version) or finding.fixed
                continue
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
def cve_json(cve):
    """CVE.org's record. It has none yet when only a distribution published it."""
    try:
        return request(CVE.format(cve), missing_ok=True) or {}
    except RuntimeError as e:
        log(f"warning: {cve} at CVE.org: {e!r}")
        return {}


def cve_record(cve):
    """(severity, description, title) from CVE.org, each may be None."""
    containers = cve_json(cve).get("containers")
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


def check_kernel(findings):
    """What kernel.org says about its own CVEs: which releases have the fix."""
    ours = [f for f in findings if f.package.name == "linux" and f.id[:4] == "CVE-"]
    for finding, record in zip(ours, each(cve_json, [f.id for f in ours], 8)):
        # 7.3.9.parlex.2 is 7.3.9 with patches.
        version = re.match(r"\d+(\.\d+)*", finding.package.version)[0]
        affected, fixed = kernel_state(record, version)
        if affected is None:
            continue
        url = KERNEL.format(finding.id.split("-")[1], finding.id)
        if affected:
            finding.confirmed = True
            finding.denied.clear()
            finding.sources["kernel.org"] = url
            finding.fixed = fixed or finding.fixed
        else:
            finding.denied["kernel.org"] = url


def kernel_state(record, version):
    """(whether `version` is affected or None, the first fixed release)."""
    if record.get("cveMetadata", {}).get("assignerShortName") != "Linux":
        return None, None
    affected, fixes = None, []
    for product in record["containers"].get("cna", {}).get("affected", []):
        entries = [v for v in product["versions"] if v.get("versionType") != "git"]
        if not entries:
            continue
        status = product.get("defaultStatus", "unknown")
        for entry in entries:
            if in_kernel_entry(version, entry):
                status = entry["status"]
            elif entry["status"] == "unaffected" and (
                compare(entry["version"], version) > 0
            ):
                fixes.append(entry["version"])
        affected = affected or status == "affected"
    series = ".".join(version.split(".")[:2]) + "."
    fixes.sort(key=functools.cmp_to_key(compare))
    same = [f for f in fixes if f.startswith(series)]
    return affected, (same or fixes or [None])[0]


def in_kernel_entry(version, entry):
    """Whether a CVE record's version entry covers `version`."""
    if compare(version, entry["version"]) < 0:
        return False
    if end := entry.get("lessThan"):
        return compare(version, end) < 0
    if end := entry.get("lessThanOrEqual"):  # "7.3.*" or "*"
        return end == "*" or (version + ".").startswith(end.removesuffix("*"))
    return version == entry["version"]


def check_records(findings, packages, config):
    """What the official CVE records say about our versions.

    A distribution lists an advisory for whatever it has patched or not, but
    the record names the program and the versions that have the problem.
    """
    ours = [f for f in findings if f.package.name != "linux" and f.id[:4] == "CVE-"]
    others = {p.name.lower() for p in packages}
    for finding, record in zip(ours, each(cve_json, [f.id for f in ours], 8)):
        cna = (record.get("containers") or {}).get("cna") or {}
        # Red Hat's products are its systems, not the program.
        products = [
            p
            for p in cna.get("affected") or []
            if "red hat" not in str(p.get("vendor", "")).lower()
        ]
        names = [w.lower() for w in own_names(finding.package, config)]
        about = [p for p in products if same_program(p, names)]
        url = f"https://www.cve.org/CVERecord?id={finding.id}"
        if about:
            verdict, fixed = record_state(about, finding.package.version)
            # "Through 4.0.6" can be the newest release of that day: a known
            # later fix says more.
            if verdict == "fixed" or (verdict == "later" and not finding.fixed):
                finding.denied["its CVE record"] = url
                finding.earlier = finding.earlier or fixed
            elif verdict == "affected":
                # A distribution that calls our version fixed has patched it,
                # unless an earlier release of our series has the fix.
                backported = finding.earlier and (
                    compare(finding.earlier, finding.package.version) < 0
                )
                if not backported:
                    finding.confirmed = True
                    finding.denied.clear()
                    finding.earlier = None
                    for name, theirs in finding.same_version.items():
                        finding.patches.setdefault(name, theirs)
                if not (finding.fixed or finding.patches):
                    finding.fixed = fixed
            continue
        text = f"{cna.get('title', '')} {cve_record(finding.id)[1] or ''}".lower()
        if any(re.search(rf"(?<![a-z]){re.escape(n)}", text) for n in names):
            continue
        for product in products:
            other = str(product.get("product", "")).lower()
            if other in others:
                finding.denied[f"its CVE record, about {other}"] = url


def own_names(package, config):
    parts = package.id.lstrip("@").split("/")[1:]
    return {package.name, "-".join(parts), *names_of(package, config)}


def same_program(product, names):
    title = str(product.get("product") or "").lower()
    if not title or title == "n/a":
        return False
    plain = {re.sub(r"[^a-z0-9]", "", n) for n in names}
    words = {re.sub(r"[^a-z0-9]", "", w) for w in [title, *re.split(r"[^a-z0-9]+", title)]}
    return bool(plain & words)


def record_state(products, version):
    """What the record says about `version`: "affected", "fixed" when a release
    up to it has the fix, "later" when it is only after the last one the record
    names, or None; and the release with the fix."""
    affected, fixes, lasts = False, [], []
    for product in products:
        for entry in product.get("versions") or []:
            if entry.get("versionType") == "git" or entry.get("status") != "affected":
                continue
            start = str(entry.get("version") or "").removeprefix("v")
            if re.match(r"\s*[<>=]", start):  # GitHub's ">= 1.2, < 1.4.1"
                start = re.sub(r"(?<=[\s<>=])v(?=\d)", "", start)
                affected |= in_range(version, start)
                fixes += re.findall(r"<\s*(\d[^\s,]*)", start)
                lasts += re.findall(r"<=\s*(\d[^\s,]*)", start)
                continue
            low = start if re.match(r"\d", start) else "0"
            end = str(entry.get("lessThan") or entry.get("lessThanOrEqual") or "")
            end = end.removeprefix("v")
            if not re.match(r"\d", end):
                # One version: the one it was found in.
                affected |= compare(version, start) == 0
                continue
            order = compare(version, end)
            if entry.get("lessThan"):
                fixes.append(end)
                affected |= compare(version, low) >= 0 and order < 0
            else:
                lasts.append(end)
                affected |= compare(version, low) >= 0 and order <= 0
    newest = functools.cmp_to_key(compare)
    if affected:
        later = [e for e in fixes if compare(e, version) > 0]
        return "affected", min(later, key=newest, default=None)
    if earlier := [e for e in fixes if compare(e, version) <= 0]:
        return "fixed", max(earlier, key=newest)
    return "later" if lasts else None, None


def in_batches(findings, size=100):
    cves = sorted({f.id for f in findings if f.id.startswith("CVE-")})
    return [cves[i : i + size] for i in range(0, len(cves), size)]


def check_epss(findings):
    batches = in_batches(findings)
    urls = [f"{EPSS}?limit=100&cve={','.join(batch)}" for batch in batches]
    scores = {
        row["cve"]: float(row["epss"])
        for answer in each(request, urls, 4)
        for row in answer["data"]
    }
    log(f"EPSS: {len(scores)} scores")
    for finding in findings:
        finding.epss = scores.get(finding.id)


def check_redhat(findings):
    batches = in_batches(findings)
    urls = [f"{REDHAT}?per_page=1000&ids={','.join(batch)}" for batch in batches]
    rated = {
        row["CVE"]: SEVERITY_NAMES.get(row["severity"], row["severity"])
        for answer in each(request, urls, 4)
        for row in answer
        if row.get("severity")
    }
    log(f"Red Hat: {len(rated)} ratings")
    for finding in findings:
        severity = rated.get(finding.id)
        if severity not in SEVERITIES:
            continue
        finding.redhat = severity
        if not severity_of(finding.record)[0]:
            finding.record["database_specific"] = {"severity": severity}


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
    named = SEVERITY_NAMES.get(named, named)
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
    if joined and (finding.denied or in_range(version, joined)):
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


# ── The dashboard ──


def severity_name(finding):
    return severity_of(finding.record)[0] or "not rated"


def rank(finding):
    """Most urgent first."""
    return (
        not finding.exploited,
        [*SEVERITIES, "not rated"].index(severity_name(finding)),
        -(finding.epss or 0),
        finding.id,
    )


def url_of(finding):
    if finding.id.startswith("CVE-"):
        return f"https://nvd.nist.gov/vuln/detail/{finding.id}"
    return f"https://osv.dev/vulnerability/{finding.id}"


def label(severity):
    """GitLab draws a reference to a label as a coloured pill."""
    return f'~"Priority::{severity.capitalize()}"' if severity in SEVERITIES else "not rated"


def percent(score):
    return f"{score:.0%}" if score >= 0.01 else "under 1%"


def notable(finding):
    """Whether it gets a line of its own rather than a place in a list."""
    return severity_name(finding) in SEVERITIES or finding.exploited or (
        (finding.epss or 0) >= LIKELY
    )


def is_prerelease(version):
    """Whether it is a pre-release, or a snapshot (6.6+20251231)."""
    return bool(re.search(r"\d[.~_-]?(alpha|beta|rc|pre|dev)|\+20\d{6}", version, re.I))


def one_of(names):
    *first, last = sorted(names)
    return f"{', '.join(first)} or {last}" if first else last


@dataclass
class Group:
    """A package's findings, and the version that fixes most of them."""

    package: Package
    findings: list
    target: str | None = None
    covered: int = 0

    def __post_init__(self):
        self.findings.sort(key=rank)
        fixes = [f.fixed for f in self.findings if f.fixed and not is_prerelease(f.fixed)]
        fixes.sort(key=functools.cmp_to_key(compare))
        if fixes:
            # One fix that needs a much later version doesn't choose it.
            self.target = fixes[math.ceil(len(fixes) * 0.9) - 1]
            self.covered = sum(compare(f, self.target) <= 0 for f in fixes)

    @property
    def key(self):
        return f"{self.package.id}@{self.package.version}"

    @property
    def patched(self):
        return [f for f in self.findings if f.patches and not self.fixes(f)]

    def fixes(self, finding):
        return bool(
            self.target and finding.fixed and compare(finding.fixed, self.target) <= 0
        )

    @property
    def section(self):
        return "update" if self.target else "patch" if self.patched else "unfixed"

    @property
    def order(self):
        first = rank(self.findings[0])
        return first[0], first[1], -len(self.findings), self.package.id

    def count(self, *severities):
        return sum(severity_name(f) in severities for f in self.findings)

    @property
    def major(self):
        """Whether the update is to another major version."""
        ours, theirs = (re.match(r"\d+", v) for v in (self.package.version, self.target))
        return not (ours and theirs and ours[0] == theirs[0])

    def advice(self):
        total, parts = len(self.findings), []
        if self.target:
            covers = "all" if self.covered == total else f"{self.covered} of {total}"
            note = ", another major version" if self.major else ""
            parts.append(f"**Update to {quote(self.target)}** (fixes {covers}{note})")
        if self.patched:
            names = one_of({n for f in self.patched for n in f.patches})
            parts.append(f"**Patch** {len(self.patched)} (from {names})")
        rest = [f for f in self.findings if not f.patches and not self.fixes(f)]
        early = sum(bool(f.fixed and is_prerelease(f.fixed)) for f in rest)
        later = sum(bool(f.fixed) for f in rest) - early
        if later:
            parts.append(f"a later version for {later}")
        if early:
            parts.append(f"only a pre-release fixes {early}")
        if unknown := len(rest) - early - later:
            whole = unknown == total
            parts.append("no known fix" if whole else f"no known fix for {unknown}")
        parts[0] = parts[0][0].upper() + parts[0][1:]
        return ", ".join(parts)


def groups_of(findings):
    packages = {}
    for finding in findings:
        key = (finding.package.id, finding.package.version)
        packages.setdefault(key, []).append(finding)
    return sorted((Group(g[0].package, g) for g in packages.values()), key=lambda g: g.order)


def box(action, target, text):
    return f"- [ ] <!-- {action}={target} -->{text}"


def overview(groups):
    rows = [
        "| Package | Critical | High | Other | Attack likely | What to do |",
        "|---|---|---|---|---|---|",
    ]
    for group in groups:
        count = [group.count("critical"), group.count("high")]
        count.append(len(group.findings) - sum(count))
        score = max((f.epss or 0 for f in group.findings), default=0)
        likely = "**exploited**" if group.findings[0].exploited else percent(score)
        numbers = " | ".join(f"**{n}**" if n and i < 2 else str(n or "") for i, n in enumerate(count))
        rows.append(
            f"| `{group.package.id}` {quote(group.package.version)} | {numbers} "
            f"| {likely} | {group.advice()} |"
        )
    return "\n".join(rows)


def folded(summary, body):
    return f"<details><summary>{summary}</summary>\n\n{body}\n\n</details>\n"


def fix_of(finding):
    if finding.fixed:
        return f"fixed in **{quote(finding.fixed)}**"
    if finding.patches:
        return f"{' and '.join(finding.patches)} {'have' if len(finding.patches) > 1 else 'has'} a patch"
    return "no known fix"


def item(finding, details=True, decisions=True):
    """One advisory's line in the dashboard, with the rest folded."""
    severity = severity_name(finding)
    facts = [label(severity)]
    if finding.exploited:
        facts.append("**exploited in the wild**")
    facts.append(fix_of(finding))
    if finding.epss is not None and finding.epss >= 0.01:
        facts.append(f"attack likely: {percent(finding.epss)}")
    if finding.redhat and finding.redhat != severity:
        facts.append(f"Red Hat says {finding.redhat}")
    line = box(
        "advisory",
        finding.key,
        f"[{finding.id}]({url_of(finding)}) {quote(summary_of(finding))}<br>"
        + ", ".join(facts),
    )
    sources = ", ".join(f"[{n}]({u})" for n, u in finding.sources.items())
    denied = ", ".join(f"[{n}]({u})" for n, u in finding.denied.items())
    about = f"  Found in: {sources}." + (f" Not affected, says: {denied}." if denied else "")
    if not details:
        return f"{line}\n\n{about}\n"
    text = ""
    if severity in ("critical", "high") or finding.exploited:
        text = quote(one_line(finding.record.get("details"), 500))
    if not decisions and not text:
        return line
    lines = [
        line,
        "",
        "  <details><summary>Details</summary>",
        "",
        *([f"  {text}", ""] if text else []),
        f"{about} Affected: `{affected_range(finding)}`",
        "",
    ]
    if decisions:
        boxes = [box(a, finding.key, text) for a, (text, _) in DECISIONS.items()]
        lines += [*(f"  {b}" for b in boxes), ""]
    lines += ["  </details>", ""]
    return "\n".join(lines)


def package_block(group, requests):
    """A package, folded: its boxes, then its advisories."""
    counts = [
        f"{n} {s}" for s in [*SEVERITIES, "not rated"] if (n := group.count(s))
    ]
    boxes = []

    def offer(action, text):
        if done := requests.get(f"{action}={group.key}"):
            boxes.append(f"- {text.split(':')[0]}: asked for, {done['url']}")
        else:
            boxes.append(box(action, group.key, text))

    if group.target:
        all_ = group.covered == len(group.findings)
        offer(
            "update",
            f"**Update to {quote(group.target)}**: opens a merge request that fixes "
            f"{'all of them' if all_ else group.covered}",
        )
    if group.patched:
        offer("patch", f"**Patch {len(group.patched)}**: opens an issue with where the patches are")
    several = len(group.findings) > 1
    if several:
        count = len(group.findings)
        boxes.append(box("advisories", group.key, f"Add all {count} advisories"))
    shown = [f for f in group.findings if notable(f)]
    rest = [f for f in group.findings if not notable(f)]
    parts = ["\n".join(boxes) + "\n"] if boxes else []
    if several:
        choices = [box(a, group.key, text) for a, (text, _) in DECISIONS.items()]
        parts.append(folded("Decide about all of them", "\n".join(choices)))
    # The answer to these is the update: only the others need a decision.
    parts += [item(f, decisions=not group.fixes(f)) for f in shown]
    if rest:
        links = ", ".join(f"[{f.id}]({url_of(f)})" for f in rest)
        parts.append(folded(f"{len(rest)} that nobody has rated yet", links))
    summary = (
        f"<code>{group.package.id}</code> {quote(group.package.version)}: "
        f"{', '.join(counts)}"
    )
    return folded(summary, "\n".join(parts))


def history(state):
    """What happened in the last days."""
    parts, today = [], date.today()
    since = str(today - timedelta(days=RECENT))
    fresh = [f for f in state["new"] if f.since >= since]
    if fresh:
        lines = [
            f"- `{g.key}`: {len(g.findings)} new"
            + (f", {n} of them critical or high" if (n := g.count("critical", "high")) else "")
            for g in groups_of(fresh)
        ]
        parts.append(folded(f"{len(fresh)} new", "\n".join(lines)))
    for what, title in (
        ("worse", "got worse"),
        ("fix", "got a fix"),
        ("gone", "no longer listed"),
    ):
        if entries := [e for e in state["log"] if e["what"] == what]:
            lines = [
                f"- {e['on']} `{e['package']}`: {', '.join(e['ids'][:12])}"
                + (f" and {len(e['ids']) - 12} more" if len(e["ids"]) > 12 else "")
                + (f" ({e['note']})" if e.get("note") else "")
                for e in entries
            ]
            count = sum(len(e["ids"]) for e in entries)
            parts.append(folded(f"{count} {title}", "\n".join(lines)))
    return "\n".join(parts)


def dashboard(state, waiting=frozenset()):
    """The issue's text."""
    groups = groups_of(state["new"])
    counts = {s: 0 for s in [*SEVERITIES, "not rated"]}
    for finding in state["new"]:
        counts[severity_name(finding)] += 1
    total = ", ".join(f"**{n}** {s}" for s, n in counts.items() if n) or "none"
    parts = [
        f"What the security databases say about the versions of Zoidberg's packages "
        f"and the registry has no advisory for yet. Checked on {state['checked']}: "
        f"{state['packages']} packages, {len(groups)} with something to do. {total}.\n",
        "Tick a box and the next run (every morning) does it. The most urgent "
        "come first.\n",
    ]
    if state["failed"]:
        parts.append(
            f"> **Not checked this time:** {', '.join(state['failed'])}. "
            "Something may be missing below.\n"
        )
    if groups:
        parts.append("## Overview\n\n" + overview(groups[:OVERVIEW]) + "\n")
        if groups[OVERVIEW:]:
            rest = groups[OVERVIEW:]
            parts.append(folded(f"{len(rest)} more packages", overview(rest)))
    else:
        parts.append("There is nothing new.\n")
    if text := history(state):
        parts.append(f"## The last {RECENT} days\n\n{text}")
    if state["open"]:
        parts.append("## Merge requests\n")
        parts += [f"- {mr['title']} (!{mr['iid']})" for mr in state["open"]]
        parts.append("")
    for section, title, text in (
        ("update", "Fixed by an update", "A newer version has the fix."),
        (
            "patch",
            "Fixed by a patch",
            "No release has the fix, but other distributions patch it.",
        ),
        ("unfixed", "No known fix", "Nothing to install yet: decide, or wait."),
    ):
        blocks = [package_block(g, state["requests"]) for g in groups if g.section == section]
        if blocks:
            parts.append(f"## {title}\n\n{text}\n\n" + "\n".join(blocks))
    for key, title, text in (
        (
            "outdated",
            "Advisories to extend",
            "Zoidberg has an advisory, but its `affected_range` leaves out the "
            "current version, which the databases say is affected.",
        ),
        (
            "updated",
            "Fixed since",
            "An update of the package fixed these. An advisory still tells people "
            "who have the older version.",
        ),
        (
            "disputed",
            "Probably not affected",
            "One source lists the version as affected, another says that it is "
            "fixed or was never affected.",
        ),
    ):
        if state[key]:
            blocks = [
                folded(
                    f"<code>{g.package.id}</code> {quote(g.package.version)}: {len(g.findings)}",
                    "\n".join(item(f, details=False) for f in g.findings),
                )
                for g in groups_of(state[key])
            ]
            parts.append(f"## {title}\n\n{text}\n\n" + "\n".join(blocks))
    decided = [
        box(
            "undo",
            key,
            f"`{key.split('#')[0]}` {key.split('#')[1]}: {decision_text(decision)}",
        )
        for key, decision in sorted(state["decisions"].items())
    ]
    closed = [item(f, details=False) for f in state["ignored"]]
    if decided or closed:
        parts.append(
            "## Decided\n\nTick a box to undo the decision, or to open the closed "
            "merge request again.\n\n"
            + folded(f"{len(decided) + len(closed)} decisions", "\n".join(decided + closed))
        )
    parts.append(
        "---\n\nWritten by `scripts/advisories/advisories.py`. The boxes are the "
        "only part to change by hand: everything else is replaced at the next run.\n\n"
        "Severities are the published CVSS score's, or else Red Hat's. \"Attack "
        "likely\" is [EPSS](https://www.first.org/epss/): the chance that someone "
        "uses it in the next 30 days."
    )
    body = "\n".join(parts)
    data = data_comment(state)
    if len(body) + len(data) > MAX_BODY:
        # Without the details everything fits.
        body = re.sub(
            r"\n  <details><summary>Details</summary>.*?  </details>\n",
            "",
            body,
            flags=re.S,
        )
    body = body[: MAX_BODY - len(data)]
    for box_id in waiting:
        body = body.replace(f"- [ ] <!-- {box_id} -->", f"- [x] <!-- {box_id} -->")
    return f"{body}\n\n{data}\n"


def decision_text(decision):
    text = DECISIONS[decision["what"]][1]
    if until := decision.get("until"):
        text += f" until {until}"
    return f"{text} ({decision['on']})"


# ── The memory ──


def short(sources, vulnerability):
    """Databases with their own ID for it, or 1 when they use the same."""
    result = {}
    for name, url in sources.items():
        own = url.removeprefix("https://osv.dev/vulnerability/")
        result[name] = 1 if own in (url, vulnerability) else own
    return result


def data_comment(state):
    """The dashboard as JSON, in a comment that GitLab doesn't show."""
    rows = []
    for section in SECTIONS:
        for finding in state[section]:
            row = {
                "id": finding.id,
                "package": finding.package.id,
                "version": finding.package.version,
                "section": section,
                "summary": summary_of(finding),
                "severity": severity_of(finding.record)[0],
                "range": affected_range(finding),
                "fixed": finding.fixed,
                "patches": finding.patches,
                "sources": short(
                    {n: u for n, u in finding.sources.items() if n not in finding.denied},
                    finding.id,
                ),
                "denied": short(finding.denied, finding.id),
                "epss": finding.epss,
                "exploited": finding.exploited,
                "since": finding.since,
                "decision": state["decisions"].get(finding.key.rsplit("@", 1)[0]),
            }
            rows.append({k: v for k, v in row.items() if v})
    data = {
        "format": 1,
        "checked": state["checked"],
        "packages": state["packages"],
        "failed": state["failed"],
        "findings": rows,
        "decisions": state["decisions"],
        "requests": state["requests"],
        "log": state["log"],
    }
    text = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    # Nothing in it may end the comment.
    for character in "<>&":
        text = text.replace(character, f"\\u{ord(character):04x}")
    return f"<!-- advisories-data\n{text.replace('--', '-\\u002d')}\n-->"


def read_data(body):
    """What the last run wrote in the issue."""
    empty = {"findings": [], "decisions": {}, "requests": {}, "log": []}
    match = re.search(r"<!-- advisories-data\n(.*?)\n-->", body, re.S)
    if match:
        try:
            return {**empty, **json.loads(match[1])}
        except ValueError as e:
            log(f"warning: the dashboard's data can't be read: {e}")
    return empty


def ticks(body):
    """The ticked boxes, as (action, target)."""
    boxes = re.findall(r"^\s*- \[[xX]\] <!-- ([a-z-]+)=(\S+) -->", body, re.M)
    return [b for b in dict.fromkeys(boxes) if b[0] in ACTIONS]


def decide(data, asked):
    """Remembers the ticked decisions, about what the dashboard showed."""
    today = date.today()
    for action, target in asked:
        if action == "undo":
            data["decisions"].pop(target, None)
        if action not in DECISIONS:
            continue
        for row in data["findings"]:
            key = f"{row['package']}#{row['id']}"
            whole = f"{row['package']}@{row['version']}"
            if f"{key}@{row['version']}" != target and (
                whole != target or row["section"] != "new"
            ):
                continue
            decision = {"what": action, "on": str(today)}
            if action == "later":
                decision["until"] = str(today + timedelta(days=LATER))
                decision["fix"] = bool(row.get("fixed") or row.get("patches"))
            decision["exploited"] = bool(row.get("exploited"))
            data["decisions"][key] = decision


def still_decided(decision, finding):
    """Whether a decision holds with what is known now."""
    if decision["what"] in ("not-built", "not-ours"):
        return True
    if finding.exploited and not decision.get("exploited"):
        return False
    if decision["what"] == "later":
        fix = bool(finding.fixed or finding.patches)
        return str(date.today()) < decision["until"] and (decision["fix"] or not fix)
    return True


def compare_with(data, state):
    """Dates the findings and logs what changed since the last run."""
    today = str(date.today())
    before = {f"{r['package']}#{r['id']}": r for r in data["findings"]}
    now = {}
    for section in SECTIONS:
        for finding in state[section]:
            key = finding.key.rsplit("@", 1)[0]
            now[key] = finding
            old = before.get(key)
            finding.since = old.get("since", "") if old else today if before else ""
    events = {}

    def note(what, package, vulnerability, text=""):
        event = events.setdefault((what, package, text), {"on": today, "what": what, "package": package, "ids": []})
        event["ids"].append(vulnerability)
        if text:
            event["note"] = text

    levels = [*SEVERITIES, None]
    listed, updated = ({f.key for f in state[k]} for k in ("new", "updated"))
    for key, row in before.items():
        finding = now.get(key)
        if row["section"] != "new":
            continue
        if not finding or finding.key in updated:
            # A database that wasn't read says nothing about what is gone.
            if not state["failed"]:
                note("gone", row["package"], row["id"])
            continue
        if finding.key not in listed:
            continue
        severity, old = severity_of(finding.record)[0], row.get("severity")
        if finding.exploited and not row.get("exploited"):
            note("worse", row["package"], row["id"], "now exploited")
        elif old and levels.index(severity) < levels.index(old):
            note("worse", row["package"], row["id"], f"from {old} to {severity}")
        if (finding.fixed or finding.patches) and not (row.get("fixed") or row.get("patches")):
            note("fix", row["package"], row["id"], re.sub(r"\*", "", fix_of(finding)))
    since = str(date.today() - timedelta(days=RECENT))
    state["log"] = [e for e in data["log"] if e["on"] >= since] + list(events.values())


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

    def still_open(self, requests):
        """The issues and merge requests boxes asked for, without closed ones."""
        result = {}
        for key, request_ in requests.items():
            try:
                current = self.call(request_["path"])
            except RuntimeError:
                current = {"state": "opened"}  # not known: ask again next time
            if current["state"] != "closed":
                result[key] = request_
        return result

    def merge_requests(self):
        """This job's merge requests, newest first."""
        label = urllib.parse.quote("Kind/Security")
        return [
            mr
            for mr in self.pages(f"merge_requests?state=all&labels={label}")
            if mr["source_branch"].startswith(BRANCH)
            and mr["source_project_id"] == mr["target_project_id"]
        ]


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


def update_request(gitlab, group):
    """Opens a merge request for the version with the fixes, or an issue when
    the recipe needs more than a new version and hash."""
    package, version = group.package, group.target
    fixed = [f for f in group.findings if group.fixes(f)]
    title = f"PKGS({package.name}): Update to {version}"
    list_ = "\n".join(
        f"- [{f.id}]({url_of(f)}) ({severity_name(f)}): {quote(summary_of(f))}"
        for f in fixed[:MAX_LISTED]
    )
    if len(fixed) > MAX_LISTED:
        list_ += f"\n- and {len(fixed) - MAX_LISTED} more"
    severity = severity_name(fixed[0])
    labels = f"{LABELS},Action::Update"
    if severity in SEVERITIES:
        labels += f",Priority::{severity.capitalize()}"
    branch = "security-update/" + re.sub(
        r"[^a-z0-9.]+", "-", f"{package.directory}-{version}".lower()
    )
    git("checkout", "-q", "-f", "-B", branch, f"origin/{gitlab.main}")
    problem = update_recipe(package, version)
    if problem:
        git("checkout", "-q", "-f", f"origin/{gitlab.main}")
        issue = gitlab.call(
            "issues",
            {
                "title": f"Security: Update {package.id} to {version}",
                "description": f"`{package.id}` {package.version} is affected by "
                f"{len(fixed)} that {quote(version)} fixes. It has to be updated "
                f"by hand: {problem}.\n\n{list_}",
                "labels": labels,
            },
        )
        return {"url": issue["web_url"], "path": f"issues/{issue['iid']}"}
    git("commit", "-q", "-S", "-a", "-m", title)
    git("push", "-q", "-f", "origin", f"HEAD:refs/heads/{branch}")
    merge_request = gitlab.call(
        "merge_requests",
        {
            "source_branch": branch,
            "target_branch": gitlab.main,
            "title": title,
            "description": f"Fixes {len(fixed)} in `{package.id}` {package.version}:\n\n"
            f"{list_}\n\nOnly the version, the revision and the hashes changed, and "
            "the hashes are those of the files downloaded just now. Before merging, "
            "read the release notes, and check what the recipe has for this version "
            "only (patches, dependencies, the packages to rebuild).",
            "labels": labels,
            "remove_source_branch": True,
        },
    )
    log(f"opened {merge_request['web_url']}")
    return {
        "url": merge_request["web_url"],
        "path": f"merge_requests/{merge_request['iid']}",
    }


def update_recipe(package, version):
    """Sets the recipe's version and hashes. Returns why it could not."""
    recipes = list((ROOT / package.directory).glob("*.pkg.lua"))
    if len(recipes) != 1:
        return "it has more than one recipe"
    recipe = recipes[0]
    text = recipe.read_text(encoding="utf-8")
    old, new = (f'ZOI.VERSION or "{v}"' for v in (package.version, version))
    if text.count(old) != 1:
        return "its version is not a plain one"
    before, after = (recipe_sources(recipe, v) for v in (package.version, version))
    if not before or len(before) != len(after):
        return "its sources can't be read"
    text = text.replace(old, new)
    changed = False
    for source, updated in zip(before, after):
        if source.get("url") == updated.get("url"):
            continue
        hashed = source.get("sha512")
        if not hashed or text.count(hashed) != 1:
            return "a source has no hash of its own"
        try:
            text = text.replace(hashed, sha512_of(updated["url"]))
        except RuntimeError as e:
            return f"a source can't be downloaded ({e})"
        changed = True
    if not changed:
        return "its sources don't depend on the version"
    text, revisions = re.subn(r'(\brevision = )"\d+"', r'\1"1"', text)
    if revisions > 1:
        return "it has more than one revision"
    recipe.write_text(text, encoding="utf-8")
    return None


def recipe_sources(recipe, version):
    result = subprocess.run(
        ["zoi", "package", "inspect", "--offline", "--json"]
        + ["--version-override", version, str(recipe)],
        cwd=ROOT,
        text=True,
        capture_output=True,
        check=False,
        stdin=subprocess.DEVNULL,
    )
    try:
        return json.loads(result.stdout).get("sources") or []
    except ValueError:
        return []


def sha512_of(urls):
    """The hash of the file, from the first address that has it."""
    error = "no https address"
    for url in [urls] if isinstance(urls, str) else urls:
        if not url.startswith("https://"):
            continue
        digest, size = hashlib.sha512(), 0
        try:
            headers = {"User-Agent": "zoidberg-advisories"}
            with urllib.request.urlopen(
                urllib.request.Request(url, headers=headers), timeout=120
            ) as response:
                while chunk := response.read(1 << 20):
                    digest.update(chunk)
                    size += len(chunk)
                    if size > MAX_SOURCE:
                        raise RuntimeError("it is too large")
        except (OSError, ValueError) as e:
            error = f"{url}: {e}"
            continue
        if size:
            return digest.hexdigest()
    raise RuntimeError(error)


def patch_request(gitlab, group):
    """Opens an issue with where to find the patches."""
    package, lines = group.package, []
    for finding in group.patched:
        places = [
            f"[{name}]({PATCHES[name].format(theirs)})"
            for name, theirs in finding.patches.items()
        ]
        commits = [
            r["url"]
            for r in finding.record.get("references") or []
            if r.get("type") == "FIX" and r.get("url", "").startswith("https://")
        ]
        lines.append(
            f"- [ ] [{finding.id}]({url_of(finding)}) ({severity_name(finding)}): "
            f"{quote(summary_of(finding))}<br>Patched by {', '.join(places)}"
            + (f". Upstream: {', '.join(commits[:3])}" if commits else "")
        )
    severity = severity_name(group.patched[0])
    labels = f"{LABELS},Action::Fix"
    if severity in SEVERITIES:
        labels += f",Priority::{severity.capitalize()}"
    issue = gitlab.call(
        "issues",
        {
            "title": f"Security: Patch {package.id} {package.version}",
            "description": "No release has these fixes yet, but other distributions "
            f"patch their `{package.name}`:\n\n" + "\n".join(lines) + "\n\nPrefer the "
            "upstream commit. Name the CVE in the patch's header: the dashboard then "
            "takes it as fixed.",
            "labels": labels,
        },
    )
    log(f"opened {issue['web_url']}")
    return {"url": issue["web_url"], "path": f"issues/{issue['iid']}"}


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
    for name, function in (
        ("CISA", enrich),
        ("kernel.org", check_kernel),
        ("CVE.org", lambda found: check_records(found, packages, config)),
        ("Red Hat", check_redhat),
        ("EPSS", check_epss),
    ):
        try:
            function(found)
        except (RuntimeError, KeyError, TypeError, ValueError) as e:
            log(f"warning: {name} was not checked: {e!r}")
            failed.append(name)
    for finding in found:
        # Some list the fix of every series: 4.0.10, and our own 3.4.12.
        finding.denied.update(doubts(finding, config))
        if finding.denied and finding.earlier and (
            compare(finding.fixed or "0", finding.package.version) > 0
            or not finding.fixed
        ):
            finding.fixed = finding.earlier
    return found, failed


def sort_findings(found, config, requests, decisions, older):
    """Puts each finding in its section of the dashboard."""
    state = {k: [] for k in SECTIONS}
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
        if opened == "opened":
            state["requested"].append(finding)
            continue
        if opened in ("merged", "locked"):
            continue
        decision = decisions.get(finding.key.rsplit("@", 1)[0])
        if decision and still_decided(decision, finding):
            state["decided"].append(finding)
        elif opened == "closed":
            state["ignored"].append(finding)
        elif finding.denied:
            state["disputed"].append(finding)
        else:
            state["updated" if older else "new"].append(finding)
    return state


def doubts(finding, config):
    """Reasons to think that the version we have is not affected."""
    package, reasons = finding.package, {}
    if finding.confirmed:
        return reasons
    url = f"https://nvd.nist.gov/vuln/detail/{finding.id}"
    if not finding.id.startswith("CVE-"):
        if finding.id.startswith("OSV-") and not finding.fixed:
            url = f"https://osv.dev/vulnerability/{finding.id}"
            reasons["found by a fuzzer, without a CVE"] = url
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
    # The same for "through": it says nothing when a later fix is known.
    before = ("before", "prior to", "<")
    if finding.fixed:
        bounds = [b for b in bounds if b[0].lower() in before] or []
    if bounds and all(
        compare(package.version, bound) >= (0 if word.lower() in before else 1)
        for word, bound in bounds
    ):
        reasons["its description"] = url
    year = int(finding.id.split("-")[1])
    if set(finding.sources) == {"openSUSE"} and year < time.gmtime().tm_year - 5:
        reasons["its age (only openSUSE lists it)"] = url
    return reasons


def older_packages(data, packages):
    """Versions the dashboard listed that the registry has updated since."""
    current = {p.id: p for p in packages}
    versions = {(row["package"], row["version"]) for row in data["findings"]}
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
    parser.add_argument("--previous", type=Path, help="the issue's text (for testing)")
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
    if options.previous:
        body = options.previous.read_text(encoding="utf-8")
    data = read_data(body)
    asked = ticks(body)
    decide(data, asked)
    decisions = data["decisions"]

    found, failed = check(packages, config)
    state = sort_findings(found, config, requests, decisions, older=False)
    if older := older_packages(data, packages):
        current = {(f.package.id, f.id) for f in found}
        gone, more = check(older, config)
        failed += more
        gone = [f for f in gone if (f.package.id, f.id) not in current]
        old = sort_findings(gone, config, requests, decisions, older=True)
        for section in ("updated", "ignored"):
            state[section] += old[section]
    failed = sorted(set(failed))
    if set(failed) >= {"OSV", "Alpine", "Debian"}:
        sys.exit("no database could be read")
    # Databases that could not be read say nothing: keep every decision then.
    if not failed:
        decided = {f.key.rsplit("@", 1)[0] for f in state["decided"]}
        decisions = {k: d for k, d in decisions.items() if k in decided}
    state |= {
        "checked": str(date.today()),
        "packages": len(packages),
        "failed": failed,
        "open": [mr for mr in requests if mr["state"] == "opened"],
        "decisions": decisions,
        "requests": gitlab.still_open(data["requests"]) if gitlab else {},
    }
    compare_with(data, state)
    log(", ".join(f"{k}: {len(state[k])}" for k in SECTIONS))

    if not options.publish:
        options.output.write_text(dashboard(state), encoding="utf-8")
        return

    failures = publish(gitlab, issue, asked, state)
    if failures:
        sys.exit("\n".join(failures))


def publish(gitlab, issue, asked, state):
    """Does what the ticked boxes ask for and updates the issue."""
    failures, waiting = [], set()
    open_groups = {g.key: g for g in groups_of(state["new"])}
    whole = {target for action, target in asked if action == "advisories"}
    for action, target in asked:
        findings = [
            f for k in ("new", "updated", "ignored", "disputed") for f in state[k]
            if f.key == target
        ]
        group = open_groups.get(target)
        try:
            if action == "advisories" and group:
                request = open_merge_request(gitlab, group.findings, len(group.findings) > 1)
                findings = group.findings
            elif action == "advisory" and findings and (
                target_package(findings[0]) not in whole
            ):
                request = open_merge_request(gitlab, findings, False)
            elif action == "update" and group and group.target:
                state["requests"][f"update={target}"] = update_request(gitlab, group)
                continue
            elif action == "patch" and group and group.patched:
                state["requests"][f"patch={target}"] = patch_request(gitlab, group)
                continue
            else:
                continue
        except (RuntimeError, OSError, subprocess.CalledProcessError) as e:
            # Its box stays ticked for the next run.
            failures.append(f"{target}: {e}")
            waiting.add(f"{action}={target}")
            continue
        state["open"].insert(0, request)
        done = {f.key for f in findings}
        for section in ("new", "updated", "ignored", "disputed"):
            state[section] = [f for f in state[section] if f.key not in done]
        state["requested"] += findings

    # A box ticked while this ran is kept for the next run.
    if issue:
        latest = gitlab.call(f"issues/{issue['iid']}")["description"] or ""
        waiting |= {f"{a}={t}" for a, t in ticks(latest) if (a, t) not in asked}
    text = dashboard(state, waiting)
    if not issue:
        issue = gitlab.call("issues", {"title": TITLE, "description": text, "labels": LABELS})
    elif issue["description"] != text:
        gitlab.call(f"issues/{issue['iid']}", {"description": text}, "PUT")
    log(f"dashboard: {issue['web_url']}, {len(text)} characters")
    return failures


def target_package(finding):
    return f"{finding.package.id}@{finding.package.version}"


if __name__ == "__main__":
    main()
