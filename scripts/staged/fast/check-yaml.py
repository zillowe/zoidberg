#!/usr/bin/env python3
"""Runs generate-child's own script from .gitlab-ci.yml on this commit, as CI
would, and checks the child pipeline it writes: GitLab's limits, the graph and
(with a copy of GitLab's CI schema, --schema FILE) the syntax.

Needs PyYAML, and jsonschema for --schema. Runs no job and asks no server.
"""

import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

import yaml


class Loader(yaml.SafeLoader):
    pass


Loader.add_constructor("!reference", lambda l, n: l.construct_sequence(n))


def flat(script):
    out = []
    for line in script:
        out += flat(line) if isinstance(line, list) else [line]
    return out


def main():
    schema = sys.argv[sys.argv.index("--schema") + 1] if "--schema" in sys.argv else None
    git = lambda *a: subprocess.run(["git", *a], capture_output=True, text=True, check=True).stdout.strip()
    ci = yaml.load(Path(".gitlab-ci.yml").read_text(), Loader)
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run(["git", "clone", "-q", "--shared", ".", f"{tmp}/ci"], check=True)
        script = "set -eo pipefail\n" + "\n".join(flat(ci["generate-child"]["script"]))
        env = {
            "PATH": "/usr/bin:/bin",
            "HOME": tmp,
            "PARLEX_IMAGE": ci["variables"]["PARLEX_IMAGE"],
            "CI_COMMIT_SHA": git("rev-parse", "HEAD"),
            "CI_COMMIT_BEFORE_SHA": git("merge-base", "HEAD", "origin/main"),
            "CI_COMMIT_MESSAGE": git("log", "-1", "--format=%B"),
        }
        p = subprocess.run(["bash", "-c", script], cwd=f"{tmp}/ci", env=env, capture_output=True, text=True)
        print(p.stdout[-300:], p.stderr[-2000:])
        if p.returncode:
            sys.exit("generate-child failed")
        text = Path(tmp, "ci/generated/child.yml").read_text()
    child = yaml.load(text, Loader)
    Path(os.environ.get("CHILD_OUT", os.devnull)).write_text(text)
    jobs = {k: v for k, v in child.items() if isinstance(v, dict) and not k.startswith(".") and k not in ("variables", "workflow")}
    planned = [k for k, v in jobs.items() if v.get("extends") == ".planned-build"]
    seen, limits = set(), {"needs": 0}
    for name, job in jobs.items():
        needs = [n["job"] for n in job.get("needs", [])]
        limits["needs"] = max(limits["needs"], len(needs))
        assert all(n in jobs for n in needs), f"{name} needs an unknown job"
        assert len(name) <= 255, name
        minutes = job.get("timeout", "5m")
        assert int(minutes.rstrip("m")) <= 180, (name, minutes)
        seen.add(name)
    # No cycles: every job can be reached.
    done = set()
    while True:
        more = {n for n in jobs if n not in done and all(d["job"] in done for d in jobs[n].get("needs", []))}
        if not more:
            break
        done |= more
    assert done == set(jobs), f"cycle among {sorted(set(jobs) - done)[:5]}"
    assert limits["needs"] <= 50 and len(jobs) <= 1950 and len(text) < 2_000_000
    print(f"{len(jobs)} jobs ({len(planned)} planned), at most {limits['needs']} needs, {len(text)} bytes: fine")
    if schema:
        import jsonschema

        rules = json.loads(Path(schema).read_text())
        for what, doc in ((".gitlab-ci.yml", ci), ("child.yml", child)):
            errors = list(jsonschema.Draft7Validator(rules).iter_errors(doc))
            for e in errors[:5]:
                print(what, list(e.path), e.message[:200])
            print(what, "schema:", "fine" if not errors else f"{len(errors)} error(s)")
            if errors:
                sys.exit(1)


if __name__ == "__main__":
    main()
