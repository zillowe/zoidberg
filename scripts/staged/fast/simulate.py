#!/usr/bin/env python3
"""Checks the plan in this work tree, and plays the run through. Runs no job.

    simulate.py check [--patches DIR]
    simulate.py run   [--fail P,P] [--fix MINUTES] [--seeds N]

`check` proves, for every planned job, what `job.sh view` gives it: the same
recipes as in the staged order for all it can install, only builds that its
`needs` guarantee to be published, and nothing of its own stage or later. And
that the commits end in the tree push-next.sh's own replay ends in, plus the
patches. It uses job.sh's rules from plan.tsv, written again here.

`run` plays the jobs with random failures and follow-up pushes, and checks at
every step that no build starts before what it needs, none is made twice and
no two pipelines work on one. It prints how long all of it takes.
"""

import argparse
import collections
import hashlib
import heapq
import json
import os
import random
import statistics
import subprocess
import sys
import tempfile
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))

import plan
from core import (
    BASE_PACKAGE,
    Patches,
    Recipes,
    View,
    ancestors,
    archive_keys,
    bits,
    blobs,
    build_deps,
    full_version,
    git,
    is_recipe,
    parse_dep,
    ref_of,
    say,
    tree,
)


def read_tsv(text):
    base, jobs, fixes = None, [], []
    for line in text.splitlines():
        f = line.split("\t")
        if f[0] == "base":
            base = f[1]
        elif f[0] == "job":
            jobs.append({"n": int(f[1]), "name": f[2], "path": f[3], "commit": f[4], "bits": f[5], "was": f[6], "marker": f[7]})
        elif f[0] == "fix":
            fixes.append((f[1], f[2]))
    return base, jobs, fixes


def yaml_needs(text):
    """{job: [needs]} read from child.yml itself, not from the planner."""
    import yaml

    out = {}
    for name, job in yaml.safe_load(text).items():
        if job.get("extends") == ".planned-build":
            out[name] = [n["job"] for n in job["needs"]]
        elif not name.startswith((".", "trial-")):
            sys.exit(f"unexpected job {name}")
    return out


def check(args):
    top = Path(git("rev-parse", "--show-toplevel"), plan.REL)
    state = json.loads((top / "state.json").read_text())
    base, jobs, _ = read_tsv((top / "plan.tsv").read_text())
    needs = yaml_needs((top / "child.yml").read_text())
    by_name = {j["name"]: j for j in jobs}
    assert set(needs) == set(by_name), "child.yml and plan.tsv name different jobs"
    # What YAML's needs guarantee, followed transitively.
    index = {j["name"]: j["n"] for j in jobs}
    assert len({j["marker"] for j in jobs}) == len(jobs), "two jobs share a marker"
    direct = [{index[d] for d in needs[j["name"]]} for j in jobs]
    assert all(d < j["n"] for j in jobs for d in direct[j["n"]]), "a job needs a later one"
    reach = ancestors(direct)
    for j in jobs:
        listed = {k for k, c in enumerate(j["bits"]) if c == "1"}
        assert listed == set(bits(reach[j["n"]])), f"{j['name']}: plan.tsv and child.yml disagree"
    recipes = Recipes(args.cache)
    root = parse_dep(BASE_PACKAGE)
    base_files = tree(base)
    order = {c: i for i, c in enumerate(git("rev-list", "--reverse", f"{base}..HEAD").split())}
    installs = 0
    views = {}
    for j in jobs:
        parent = git("rev-parse", j["commit"] + "^")
        if parent not in views:
            files = tree(parent)
            packages = recipes.load(files, [p for p in files if is_recipe(p)])
            views[parent] = (files, packages, View({p: v for p, v in packages.items() if "error" not in v}))
        files, packages, staged_view = views[parent]
        earlier = {k["n"] for k in jobs if order[k["commit"]] <= order.get(parent, -1)}
        needed = set(bits(reach[j["n"]]))
        assert needed <= earlier, f"{j['name']} needs a build of its own stage or a later one"
        # job.sh view: take out what is not needed, put back what was at base.
        seen = dict(files)
        for k in earlier - needed:
            seen.pop(jobs[k]["path"], None)
        for k in earlier - needed:
            if jobs[k]["was"] != "-":
                seen[jobs[k]["was"]] = base_files[jobs[k]["was"]]
        mine = recipes.load({**tree(j["commit"])}, [j["path"]])[j["path"]]
        assert "error" not in mine, j["path"]
        assert full_version(mine) == state["jobs"][j["n"]]["full"]
        wanted = build_deps(mine) | {root}
        in_stage_order = {n[0] for n in staged_view.closure(wanted)}
        changed = {p: v for p, v in seen.items() if is_recipe(p) and files.get(p) != v}
        gone = {p for p in files if is_recipe(p) and p not in seen}
        mixed = {p: v for p, v in packages.items() if p not in gone and "error" not in v}
        mixed.update(recipes.load(seen, list(changed)))
        view = View(mixed)
        assert {n[0] for n in view.closure(wanted)} == in_stage_order, f"{j['name']}: installs other packages"
        built = {ref_of_job(state, k): k for k in earlier}
        for ref in in_stage_order:
            path = view.path.get(ref)
            assert path is not None and seen[path] == files[staged_view.path[ref]], f"{j['name']}: another {ref}"
            if ref in built:
                assert built[ref] in needed, f"{j['name']} installs {ref} without needing its build"
            installs += 1
    recipes.close()
    say(f"{len(jobs)} jobs: each installs what the staged order gives it ({installs} packages looked at), all published by then")
    nothing_to_look_up(top, base)
    if not state["trial"]:
        same_tree(args, state, base)


def nothing_to_look_up(top, base):
    """zoi sync finds a line for every recipe of base, with every archive."""
    lines = {}
    for text in git("show", f"{base}:index/linux-amd64.jsonl").splitlines()[1:] + (top / "index.jsonl").read_text().splitlines():
        line = json.loads(text)
        lines[line["path"]] = line
    files = tree(base)
    recipes = [p for p in files if is_recipe(p)]
    contents = blobs({files[p][1] for p in recipes})
    left = {}
    for p in recipes:
        digest = "sha512-" + hashlib.sha512(contents[files[p][1]]).hexdigest()
        line = lines.get(p)
        if line is None or line["recipe"] != digest:
            left[p] = "no line"
        elif any(k not in line["archives"] for k in archive_keys(line["package"])):
            left[p] = "an archive was never looked up"
        elif any(v and not (v.get("hash") and v.get("size")) for v in line["archives"].values()):
            left[p] = "no hash or size"
    assert not left, f"{len(left)} package(s) every job would look up: {list(left.items())[:5]}"
    null = [p for p in recipes if any(v is None for v in lines[p]["archives"].values())]
    say(f"index: {len(recipes)} recipes, nothing left to look up; not published: {null}")


def ref_of_job(state, n):
    return state["jobs"][n]["ref"]


def same_tree(args, state, base):
    """push-next.sh itself, run for every stage that is left, on a local copy."""
    staged, skip = state["staged"], set(state["skipped"])
    with tempfile.TemporaryDirectory(prefix="zb-sim-") as d:
        objects = git("rev-parse", "--path-format=absolute", "--git-path", "objects")
        run = lambda *a, **k: subprocess.run(a, check=True, capture_output=True, text=True, **k).stdout.strip()
        run("git", "init", "-q", "--bare", f"{d}/o.git")
        Path(d, "o.git/objects/info/alternates").write_text(objects + "\n")
        for name, ref in (("main", base), ("staged", staged)):
            run("git", "-C", f"{d}/o.git", "update-ref", f"refs/heads/{name}", git("rev-parse", ref))
        run("git", "-C", f"{d}/o.git", "symbolic-ref", "HEAD", "refs/heads/main")
        run("git", "clone", "-q", "--shared", "--no-checkout", f"{d}/o.git", f"{d}/w")
        run("git", "-C", f"{d}/w", "config", "user.name", "sim")
        run("git", "-C", f"{d}/w", "config", "user.email", "sim@localhost")
        Path(d, "s").mkdir()
        for f in ("push-next.sh", "moves.txt"):
            Path(d, "s", f).write_text(git("show", f"{base}:scripts/staged/{f}") + "\n")
        env = {**os.environ, "STAGED_CONTINUE": "1", "SIGN": "--no-gpg-sign", "CI_DEFAULT_BRANCH": "main", "TMPDIR": d}
        env.pop("CI_COMMIT_SHA", None)
        total = len(git("rev-list", f"{git('merge-base', staged, base)}..{staged}").split())
        pushes = 0
        for _ in range(total + 1):
            p = subprocess.run(
                ["bash", f"{d}/s/push-next.sh", git("rev-parse", staged)],
                cwd=f"{d}/w", env=env, capture_output=True, text=True,
            )
            if "Everything is pushed" in p.stdout:
                break
            # The last commits are the skipped ones: stop before them.
            on = int(p.stdout.split("commit ")[1].split(" of")[0]) if "commit " in p.stdout else 0
            if p.returncode:
                sys.exit(f"push-next.sh: {p.stdout[-500:]}{p.stderr[-500:]}")
            pushes += 1
            if on + 1 in skip:
                run("git", "-C", f"{d}/o.git", "update-ref", "refs/heads/main", run("git", "-C", f"{d}/o.git", "rev-parse", "main^"))
                assert all(n > on for n in skip) and len(skip) == total - on, "only the last commits can be skipped"
                pushes -= 1
                break
        theirs = run("git", "-C", f"{d}/o.git", "rev-parse", "main")
        run("git", "fetch", "-q", f"{d}/o.git", "main")
        files = tree(theirs)
    if args.patches:
        patches = Patches(args.patches, base)
        for part in patches.pending:
            files = patches.run(files, part) or sys.exit(f"{part['name']}: {patches.why[part['name']]}")
    mine = tree("HEAD")
    odd = sorted(p for p in files.keys() | mine.keys() if files.get(p) != mine.get(p) and not p.startswith(plan.REL + "/"))
    if odd:
        sys.exit(f"{len(odd)} files differ from push-next.sh's result: {odd[:10]}")
    say(f"same tree as {pushes} pushes by push-next.sh{' and the patches' if args.patches else ''}")


# ── Playing the run ──


def play(jobs, needs, fail, fix, rng, start=6.0):
    """Minutes until everything is published, job minutes, pushes, first run's share."""
    count = len(jobs)
    anc = ancestors(needs)
    published, failed = {}, {}
    owner = {}  # job: the pipeline that has it
    broken = {n: 0 for n in range(count)}
    for n in range(count):
        # How often it fails before its recipe is right.
        while broken[n] < 4 and rng.random() < (fail if broken[n] == 0 else 0.35):
            broken[n] += 1
    attempts = collections.Counter()
    events, spent, pushes, now = [], 0.0, 0, 0.0
    fixed = set()
    first_share = None

    def launch(todo, at):
        nonlocal pushes
        pushes += 1
        for n in todo:
            assert n not in published, "built twice"
            assert owner.get(n) is None, "two pipelines have one build"
            owner[n] = pushes
        for n in todo:
            try_start(n, at + start)

    def try_start(n, at):
        inside = [d for d in needs[n] if d not in published]
        if any(d in failed for d in inside) or inside:
            return
        nonlocal spent
        minutes = jobs[n]["minutes"]
        bad = attempts[n] < broken[n]
        attempts[n] += 1
        for d in bits(anc[n]):
            assert d in published and published[d] <= at + 1e-9, "started before what it needs"
        # A failed build takes about as long as a good one (measured).
        spent += minutes
        heapq.heappush(events, (at + minutes, 0, n, bad))

    launch(range(count), 0.0)
    after = [set() for _ in range(count)]
    for n, d in enumerate(needs):
        for x in d:
            after[x].add(n)
    pending = False
    while events:
        now, kind, n, bad = heapq.heappop(events)
        if kind == 0 and bad:
            failed[n] = now
            # Whoever waits for it never starts in this pipeline.
            if not pending:
                heapq.heappush(events, (now + fix, 1, -1, False))
                pending = True
        elif kind == 0:
            published[n] = now
            for x in after[n]:
                if owner.get(x) is not None and x not in published and x not in failed:
                    try_start(x, now)
        else:
            # A push with all repairs so far, by plan.py's own rules.
            pending = False
            running = {e[2] for e in events if e[1] == 0}
            active = {x for x in range(count) if owner.get(x) is not None and x not in published and x not in failed}
            todo, later, busy = plan.follow_up(jobs, needs, set(published), active, set(failed))
            assert not set(todo) & running, "a running build is planned again"
            if first_share is None:
                first_share = len(published) / count
            for x in todo:
                owner[x] = None
                failed.pop(x, None)
            if todo:
                launch(todo, now)
            left = set(range(count)) - set(published)
            if left and not any(e[1] == 0 for e in events) and not todo:
                raise AssertionError("stuck")
        # Builds that waited for one of another pipeline need a later push.
        if not pending and len(published) < count and not any(e[1] == 0 for e in events):
            heapq.heappush(events, (now + 1, 1, -1, False))
            pending = True
    assert len(published) == count
    return now, spent, pushes, first_share if first_share is not None else 1.0


def stage_by_stage(jobs, fail, fix, rng, overhead=25.0):
    """The same builds as pushed until now: a pipeline per stage, repaired
    until everything in it is published, each push with its overhead."""
    stages = collections.defaultdict(list)
    for j in jobs:
        stages[j["stage"]].append(j)
    now, spent, pushes = 0.0, 0.0, 0
    for _, members in sorted(stages.items()):
        left, first = members, True
        while left:
            pushes += 1
            now += overhead + max(j["minutes"] for j in left)
            bad = [j for j in left if rng.random() < (fail if first else 0.35)]
            spent += sum(j["minutes"] for j in left) + sum(j["minutes"] for j in bad)  # retried once
            if bad:
                now += fix
            left, first = bad, False
    return now, spent, pushes


def run(args):
    state = plan.load_state()
    jobs, needs = state["jobs"], [set(n) for n in state["needs"]]
    print(f"{len(jobs)} builds; a repair push {args.fix} min after the first failure since the last one")
    print("fail  pipeline(s)  hours: median  90 %   charged: median  90 %   done before the first repair")
    for fail in [float(x) for x in args.fail.split(",")]:
        rows = [play(jobs, needs, fail, args.fix, random.Random(seed)) for seed in range(args.seeds)]
        pick = lambda i, q: sorted(r[i] for r in rows)[min(len(rows) - 1, int(len(rows) * q))]
        print(
            f"{fail:4.0%}  {statistics.median(r[2] for r in rows):6.0f}      {pick(0, 0.5) / 60:14.1f} {pick(0, 0.9) / 60:5.1f}"
            f"   {pick(1, 0.5) * plan.SHARE:15.0f} {pick(1, 0.9) * plan.SHARE:5.0f}   {statistics.median(r[3] for r in rows):6.0%}"
        )
        old = [stage_by_stage(jobs, fail, args.fix, random.Random(seed)) for seed in range(args.seeds)]
        print(f"      stage by stage: {statistics.median(r[2] for r in old):.0f} pipelines, {statistics.median(r[0] for r in old) / 60:.1f} h, {statistics.median(r[1] for r in old) * plan.SHARE:.0f} charged for builds")


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="command", required=True)
    cache = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache"), "zoi-agent-envs", "fast-recipes")
    c = sub.add_parser("check")
    c.set_defaults(run=check)
    c.add_argument("--cache", default=cache)
    c.add_argument("--patches")
    c = sub.add_parser("run")
    c.set_defaults(run=run)
    c.add_argument("--fail", default="0,0.1,0.2,0.3")
    c.add_argument("--fix", type=float, default=60)
    c.add_argument("--seeds", type=int, default=100)
    args = p.parse_args()
    args.run(args)


if __name__ == "__main__":
    main()
