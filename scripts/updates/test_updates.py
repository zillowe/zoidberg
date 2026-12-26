#!/usr/bin/env python3
"""Tests of updates.py without a network, GitLab or Zoi.

Usage: python3 -I scripts/updates/test_updates.py   (needs git and gpg)
"""

import copy
import hashlib
import importlib.util
import io
import json
import lzma
import os
import shutil
import subprocess
import sys
import tarfile
import tempfile
import unittest
from argparse import Namespace
from datetime import date
from pathlib import Path
from unittest import mock

sys.dont_write_bytecode = True
SPEC = importlib.util.spec_from_file_location("updates", Path(__file__).with_name("updates.py"))
u = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(u)

RECIPE = """local version = ZOI.VERSION or "{version}"
metadata({{
	name = "{name}",
	version = version,
	revision = "3",
	sources = {{ {{ url = "https://up.example/{name}-" .. version .. ".tar", sha512 = "{sha512}"{sig} }} }},
}})
"""


def sha(data):
    return hashlib.sha512(data).hexdigest()


def gpg(home, *arguments, **options):
    return subprocess.run(
        ["gpg", "--homedir", home, "--batch", "--pinentry-mode", "loopback", "--passphrase", ""]
        + list(arguments),
        check=True,
        capture_output=True,
        **options,
    ).stdout


class Base(unittest.TestCase):
    """A registry of three packages, and an upstream of a few files."""

    @classmethod
    def setUpClass(cls):
        cls.keys = tempfile.TemporaryDirectory()
        os.chmod(cls.keys.name, 0o700)
        cls.fprs = {}
        for name in ("upstream", "stranger"):
            gpg(cls.keys.name, "--quick-gen-key", f"{name}@example.org", "ed25519", "sign", "never")
            rows = gpg(cls.keys.name, "--with-colons", "--list-keys", f"{name}@example.org").decode()
            cls.fprs[name] = next(l.split(":")[9] for l in rows.split("\n") if l.startswith("fpr"))

    @classmethod
    def tearDownClass(cls):
        subprocess.run(["gpgconf", "--homedir", cls.keys.name, "--kill", "all"], check=False)
        cls.keys.cleanup()

    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name).resolve() / "tree"
        self.web = {}
        self.signed = {}
        for name in ("alpha", "beta", "gamma"):
            self.recipe(name, "1.0.0")
            self.web[f"https://up.example/{name}-1.0.1.tar"] = f"{name} 1.0.1".encode()
        self.config = {
            "new_days": 3,
            "open_limit": 10,
            "max_download_gib": 1,
            "dependents": 1,
            "group_builds": 12,
            "project": 1,
            "by_hand": {},
            "dashboard": {"title": "Packages Dashboard", "author": 9},
            "group": [],
        }
        for patch in (
            mock.patch.object(u, "ROOT", self.root),
            mock.patch.object(u, "zoi", lambda *a: subprocess.CompletedProcess(a, 0, "", "")),
            mock.patch.object(u, "sources_of", self.sources),
            mock.patch.object(u.OPENER, "open", self.fetch),
            mock.patch.object(u, "log", lambda *a: None),
        ):
            patch.start()
            self.addCleanup(patch.stop)

    def recipe(self, name, version, sig=None):
        path = self.root / "core" / name / f"{name}.pkg.lua"
        path.parent.mkdir(parents=True, exist_ok=True)
        old = sha(f"{name} {version}".encode())
        text = RECIPE.format(name=name, version=version, sha512=old, sig="")
        path.write_text(text)
        if sig:
            keys = path.parent / "keys/pgp"
            keys.mkdir(parents=True, exist_ok=True)
            fpr = self.fprs["upstream"]
            (keys / f"{fpr}.asc").write_bytes(gpg(self.keys.name, "--armor", "--export", fpr))
            self.signed[name] = {"sig": [sig], "keys": [fpr]}
        return path

    def sources(self, recipe, version):
        name = recipe.parent.name
        old = u.re.search(r'sha512 = "(\w+)"', recipe.read_text())[1]
        return [
            {"url": f"https://up.example/{name}-{version}.tar", "sha512": old, **self.signed.get(name, {})}
        ]

    def fetch(self, request, timeout=None):
        if request.full_url not in self.web:
            raise u.urllib.error.HTTPError(request.full_url, 404, "Not Found", {}, None)
        return io.BytesIO(self.web[request.full_url])

    def prepare(self, lines, requests=()):
        work = self.root.parent
        (work / "dashboard").write_text("## Available Updates\n\n" + "\n".join(lines) + "\n")
        (work / "requests").write_text(json.dumps(list(requests)))
        u.prepare(
            Namespace(
                dashboard=work / "dashboard",
                merge_requests=work / "requests",
                output=work / "updates.json",
            ),
            self.config,
        )
        return json.loads((work / "updates.json").read_text())

    def failure(self, lines):
        data = self.prepare(lines)
        self.assertEqual(data["updates"], [])
        return data["answers"][0]["what"]

    def versions(self, data):
        return {c["package"]: c["new"] for x in data["updates"] for c in x["changes"]}


def line(target, new="1.0.1", box="x", note="", old="1.0.0", shown=None):
    label = f"{target[6:]} (3 packages)" if target.startswith("group:") else f"@{target}"
    text = f"- [{box}] <!-- update={target}@{new} --> {label}: `{old}` → `{shown or new}`"
    return f"{text}, first seen 2026-12-20" + (f" <!-- note -->— {note}" if note else "")


TICK = [line("core/alpha")]


class Versions(unittest.TestCase):
    def test_refused(self):
        for old, new in (
            ("1.0", "1.0"),
            ("1.3", "1.2"),
            ("0.5.3", "9ac3c7c910e6f1b57ef1e2a1a71c980164c61711"),
            ("1.0", '1.1" .. os.execute("x")'),
            ("1.0", "1.1\n"),
            ("1.0", "../1.1"),
        ):
            self.assertTrue(u.why_not(old, new), new)

    def test_marks(self):
        for old, new, mark in (
            ("1.9.8", "2.0.0", "major"),
            ("0.15.0", "0.16.0", "major"),
            ("1.9", "2026.1", "major"),
            ("2.56.1", "2.98.0", "unusual"),
            ("2.44.8", "2.90.3", "unusual"),
            ("1.3.21", "1.04", "written"),
            ("9.4", "9.5b1", "written"),
            ("9.4", "9.5-rc1", "written"),
            ("9.2.1531", "9.2.1590", None),
            ("202608", "202611", None),
            ("2026.12.06", "2027.1.2", None),
            ("0.414", "0.415", None),
            ("9.9", "9.10", None),
            ("2026d", "2026e", None),
            ("9.9p1", "9.9p2", None),
            ("2026-12-14", "2026-12-21", None),
        ):
            self.assertIsNone(u.why_not(old, new), new)
            self.assertEqual([m.split()[0].strip(":") for m in u.marks(old, new)], [mark] if mark else [], new)


class Dashboard(unittest.TestCase):
    def test_hidden_part_is_what_is_shown(self):
        self.assertTrue(u.entries(line("core/a"))["core/a@1.0.1"]["ticked"])
        self.assertFalse(u.entries(line("core/a", box=" "))["core/a@1.0.1"]["ticked"])
        self.assertIn("group:g@2", u.entries(line("group:g", "2")))
        self.assertEqual(u.entries(line("core/a", shown="1.0.2")), {})
        self.assertEqual(u.entries(line("core/a").replace("@core/a:", "@core/b:")), {})

    def test_answers(self):
        body = "\n".join(["x", line("core/a", note="old"), line("core/b"), "y"])
        text = u.answer(body, "core/a@1.0.1", *u.reply_text("failed", "no\n/close @all <b> [x](y) !1 #2"))
        rows = text.split("\n")
        self.assertEqual((rows[0], rows[2:]), ("x", [line("core/b"), "y"]))
        self.assertTrue(rows[1].startswith("- [ ]"))
        note = rows[1].split("<!-- note -->")[1]
        self.assertFalse(set("@<>[]!#") & set(note))
        self.assertNotIn("old", note)
        self.assertIn("core/a@1.0.1", u.entries(text))
        self.assertIn("[x]", u.answer(body, "core/a@1.0.1", *u.reply_text("open", 12)))

    def test_ticks_in_notes(self):
        real = "marked the checklist item **update\\=core/nano\\@9\\.4 \\@core/nano\\: 9\\.3 → 9\\.4\\, first seen 2026\\-12\\-20** as completed"
        match = u.TICKED.fullmatch(real.replace("\\", ""))
        self.assertEqual(match.groups(), ("core/nano@9.4", "completed"))


class Prepare(Base):
    def test_ticked_only(self):
        data = self.prepare([line("core/alpha"), line("core/beta", box=" ")])
        self.assertEqual(self.versions(data), {"core/alpha": "1.0.1"})
        self.assertEqual(self.prepare([line("core/alpha", box=" ")])["updates"], [])
        # The tree is left as it was.
        self.assertIn('"1.0.0"', (self.root / "core/alpha/alpha.pkg.lua").read_text())

    def test_the_ticked_version_only(self):
        self.web["https://up.example/alpha-1.0.2.tar"] = b"x"
        data = self.prepare([line("core/alpha"), line("core/alpha", "1.0.2", " ")])
        self.assertEqual(self.versions(data), {"core/alpha": "1.0.1"})
        data = self.prepare([line("core/alpha"), line("core/alpha", "1.0.2")])
        self.assertEqual(self.versions(data), {"core/alpha": "1.0.2"})
        self.assertEqual(data["answers"][0]["key"], "core/alpha@1.0.1")

    def test_major_needs_one_tick(self):
        self.web["https://up.example/alpha-2.0.0.tar"] = b"x"
        update = self.prepare([line("core/alpha", "2.0.0")])["updates"][0]
        self.assertTrue(u.title_of(update).endswith("[major version]"))
        self.assertIn("**Major version.**", u.description_of(update, self.config))

    def test_age(self):
        update = self.prepare(TICK)["updates"][0]
        for day, warned in ((20, "today"), (21, "yesterday"), (22, "2 days ago"), (23, None)):
            text = u.description_of(update, self.config, date(2026, 12, day))
            self.assertEqual("First seen only" in text, bool(warned))
            self.assertIn(f"First seen only {warned}" if warned else "3 days ago", text)

    def test_by_hand(self):
        self.config["by_hand"] = {"core/alpha": "ask"}
        self.assertEqual(self.failure(TICK), "by hand: ask")

    def test_same_file_under_a_new_version(self):
        self.web["https://up.example/alpha-1.0.1.tar"] = b"alpha 1.0.0"
        self.assertIn("same file", self.failure(TICK))

    def test_source_without_the_version(self):
        with mock.patch.object(u, "sources_of", lambda r, v: [{"url": "https://up.example/a", "sha512": "0"}]):
            self.assertIn("don't depend", self.failure(TICK))

    def test_http_is_refused(self):
        with mock.patch.object(u, "sources_of", lambda r, v: [{"url": f"http://up.example/{v}", "sha512": "0"}]):
            self.assertIn("https", self.failure(TICK))
        with self.assertRaises(u.urllib.error.URLError):
            u.HttpsOnly().redirect_request(None, None, 302, "", {}, "http://up.example/")

    def patched(self, old, new, strip=""):
        """alpha with a patch of a.txt, whose text is `old` and then `new`."""

        def tar(text):
            data = io.BytesIO()
            with tarfile.open(fileobj=data, mode="w:gz") as f:
                info = tarfile.TarInfo("alpha/a.txt")
                info.size = len(text)
                f.addfile(info, io.BytesIO(text.encode()))
            return data.getvalue()

        self.web["https://up.example/alpha-1.0.0.tar"] = tar(old)
        self.web["https://up.example/alpha-1.0.1.tar"] = tar(new)
        recipe = self.recipe("alpha", "1.0.0")
        text = recipe.read_text().replace(sha(b"alpha 1.0.0"), sha(tar(old)))
        recipe.write_text(text + "-- fix.patch")
        (recipe.parent / "patches").mkdir(exist_ok=True)
        name = strip + "a.txt"
        (recipe.parent / "patches/fix.patch").write_text(
            f"--- a/{name}\n+++ b/{name}\n@@ -1 +1 @@\n-one\n+two\n"
        )

    @unittest.skipUnless(shutil.which("patch"), "needs patch")
    def test_patches(self):
        self.patched("one\n", "one\nmore\n")
        self.assertEqual(self.prepare(TICK)["updates"][0]["changes"][0]["patches"], "apply")
        self.patched("one\n", "three\n")
        self.assertIn("patch fix.patch does not apply", self.failure(TICK))
        # It doesn't fit the old source either: the recipe has another way.
        self.patched("one\n", "one\nmore\n", "else/")
        self.assertEqual(self.prepare(TICK)["updates"][0]["changes"][0]["patches"], "unknown")

    def signed_by(self, name, data, suffix=".sig"):
        self.recipe("alpha", "1.0.0", suffix)
        fpr = self.fprs[name]
        return gpg(self.keys.name, "--local-user", fpr, "--detach-sign", input=data)

    def test_signature(self):
        url = "https://up.example/alpha-1.0.1.tar"
        self.web[url + ".sig"] = self.signed_by("upstream", self.web[url])
        data = self.prepare(TICK)
        self.assertEqual(data["updates"][0]["changes"][0]["files"][0]["key"], self.fprs["upstream"])

    def test_bad_signatures(self):
        url = "https://up.example/alpha-1.0.1.tar"
        for name, data in (("stranger", self.web[url]), ("upstream", b"another file")):
            self.web[url + ".sig"] = self.signed_by(name, data)
            self.assertIn("not a good one", self.failure(TICK))
        self.web[url + ".sig"] = b"nonsense"
        self.assertIn("not a good one", self.failure(TICK))
        del self.web[url + ".sig"]
        self.assertIn("can't be downloaded", self.failure(TICK))

    def test_signature_of_the_contents(self):
        url = "https://up.example/alpha-1.0.1.tar"
        self.web[url + ".sig"] = self.signed_by("upstream", self.web[url])
        self.signed["alpha"]["sig_decompressed"] = True
        self.web[url] = lzma.compress(self.web[url])
        self.assertEqual(len(self.prepare(TICK)["updates"]), 1)

    def test_second_source(self):
        fedora = "https://src.fedoraproject.org/rpms/alpha/raw/rawhide/f/sources"
        good = sha(b"alpha 1.0.1")
        self.web[fedora] = f"SHA512 (alpha-1.0.1.tar) = {good}\n".encode()
        data = self.prepare(TICK)
        self.assertEqual(data["updates"][0]["changes"][0]["files"][0]["same"], "Fedora")
        self.web[fedora] = f"SHA512 (alpha-1.0.1.tar) = {'0' * 128}\n".encode()
        self.assertIn("Fedora has another hash", self.failure(TICK))
        # An older release's file says nothing.
        self.web[fedora] = f"SHA512 (alpha-1.0.0.tar) = {'0' * 128}\n".encode()
        self.assertEqual(len(self.prepare(TICK)["updates"]), 1)

    def test_second_source_without_an_answer(self):
        def fetch(request, timeout=None):
            if "fedoraproject" in request.full_url:
                raise TimeoutError
            return self.fetch(request)

        with mock.patch.object(u.OPENER, "open", fetch):
            data = self.prepare(TICK)
        text = u.description_of(data["updates"][0], self.config)
        self.assertIn("a server did not answer", text)

    def test_known_requests(self):
        def kind(state, lines=TICK, branch="update/core-alpha/1.0.1"):
            data = self.prepare(lines, [{"source_branch": branch, "state": state, "iid": 12}])
            return len(data["updates"]), [(a["kind"], a["what"]) for a in data["answers"]]

        for state, said in (("closed", "closed"), ("merged", "merged"), ("opened", "open")):
            self.assertEqual(kind(state), (0, [(said, 12)]))
        # Ticked again after the job said that it was closed.
        again = [line("core/alpha", note=u.reply_text("closed", 12)[0])]
        self.assertEqual(kind("closed", again), (1, []))
        self.assertEqual(kind("opened", branch="update/core-alpha/1.0.0.9"), (0, [("waits", 12)]))
        many = [{"source_branch": f"update/x/{i}", "state": "opened", "iid": i} for i in range(10)]
        self.assertEqual(self.prepare(TICK, many)["answers"][0]["kind"], "full")

    def test_group_of_one_version(self):
        members = ["core/alpha", "core/beta", "core/gamma"]
        self.config["group"] = [{"name": "abc", "members": members, "same_version": True}]
        data = self.prepare([line("group:abc")])
        self.assertEqual(self.versions(data), dict.fromkeys(members, "1.0.1"))
        self.assertEqual(len(data["updates"]), 1)
        u.checked(data, self.config)
        del self.web["https://up.example/gamma-1.0.1.tar"]
        self.assertIn("core/gamma: ", self.failure([line("group:abc")]))

    def test_group_with_own_versions(self):
        self.config["group"] = [{"name": "abc", "members": ["core/alpha", "core/beta", "core/gamma"]}]
        self.web["https://up.example/beta-1.2.tar"] = b"b"
        lines = [line("core/alpha"), line("core/beta", "1.2"), line("core/gamma", box=" ")]
        data = self.prepare(lines)
        self.assertEqual(self.versions(data), {"core/alpha": "1.0.1", "core/beta": "1.2"})
        u.checked(data, self.config)
        self.assertEqual(data["updates"][0]["left"], ["core/gamma"])
        self.assertIn("were not ticked", u.description_of(data["updates"][0], self.config))


class Open(Base):
    """`open`, with a local Git remote and a GitLab that only takes notes."""

    def setUp(self):
        super().setUp()
        self.data = self.prepare(TICK)
        remote = self.root.parent / "remote.git"
        run = lambda *a: subprocess.run(["git", *a], cwd=self.root, check=True, capture_output=True, text=True)
        self.run_git = lambda *a: run(*a).stdout.strip()
        subprocess.run(["git", "init", "-q", "--bare", str(remote)], check=True)
        run("init", "-q", "-b", "main")
        for key, value in (
            ("user.name", "Bot"),
            ("user.email", "bot@example.org"),
            ("user.signingkey", self.fprs["stranger"]),
            ("commit.gpgsign", "false"),
            ("gpg.format", "openpgp"),
        ):
            run("config", key, value)
        run("remote", "add", "origin", str(remote))
        # A repository only takes push options (ci.skip) if it says so.
        subprocess.run(["git", "-C", str(remote), "config", "receive.advertisePushOptions", "true"], check=True)
        run("add", ".")
        run("commit", "-q", "-m", "start")
        run("push", "-q", "origin", "main")
        run("fetch", "-q", "origin")
        self.calls = calls = []
        self.issue = issue = {
            "iid": 2,
            "title": "Packages Dashboard",
            "author": {"id": 9},
            "description": "\n".join([line("core/alpha"), line("core/beta", box=" ")]),
        }
        self.notes = notes = [self.note(5)]
        self.level = level = {5: 40, 6: 30, 9: 40}

        class Fake(u.GitLab):
            def call(self, path, data=None, method=None, missing_ok=False):
                if data is not None:
                    calls.append((method, path, data))
                    return {"iid": 12, "web_url": "https://gitlab.example/12"}
                if path.endswith("/user"):
                    return {"id": 8}
                if path.startswith("members/all/"):
                    user = int(path.rsplit("/", 1)[1])
                    return {"access_level": level[user], "state": "active"} if user in level else None
                if path == "protected_branches/main":
                    return {"merge_access_levels": [{"access_level": 40, "user_id": None, "group_id": None}]}
                raise AssertionError(path)

            def pages(self, path):
                return iter(notes if "/notes?" in path else [] if "merge_requests" in path else [issue])

        patch = mock.patch.object(u, "GitLab", Fake)
        patch.start()
        self.addCleanup(patch.stop)
        environment = mock.patch.dict(os.environ, {"GNUPGHOME": self.keys.name})
        environment.start()
        self.addCleanup(environment.stop)

    def note(self, user, state="completed", system=True, key="core/alpha@1.0.1"):
        body = f"marked the checklist item **update\\={key} \\@core/alpha\\: 1 → 2** as {state}"
        return {"system": system, "body": body, "author": {"id": user, "username": f"user{user}"}}

    def requests(self):
        return [c for c in self.calls if c[1] == "merge_requests"]

    def refused(self, *notes):
        """Runs with these notes, newest first. Returns the answer."""
        self.notes[:] = notes
        self.calls.clear()
        u.open_requests(self.data, self.config)
        self.assertEqual(self.requests(), [])
        self.assertEqual(self.calls[0][:2], ("PUT", "issues/2"))
        first, second = self.calls[0][2]["description"].split("\n")
        self.assertTrue(first.startswith("- [ ]"))
        self.assertEqual(second, line("core/beta", box=" "))
        return first

    def test_only_ticks_of_those_who_may_merge(self):
        self.assertIn("user6 ticked it, who may not merge", self.refused(self.note(6), self.note(5)))
        self.assertIn("user7 ticked it", self.refused(self.note(7)))
        # The runner's own bot, no note, a comment that looks like one, a tick
        # for another version, and one taken back.
        self.assertIn("may not merge", self.refused(self.note(9)))
        for notes in (
            [],
            [self.note(5, system=False)],
            [self.note(5, key="core/alpha@1.0.0.5")],
            [self.note(5, "incomplete"), self.note(5)],
        ):
            self.assertIn("no note of who", self.refused(*notes))

    def test_unticked_meanwhile(self):
        self.issue["description"] = line("core/alpha", box=" ")
        u.open_requests(self.data, self.config)
        self.assertEqual(self.calls, [])

    def test_opens(self):
        u.open_requests(self.data, self.config)
        branch = "origin/update/core-alpha/1.0.1"
        self.run_git("fetch", "-q", "origin")
        changes = self.run_git("diff", "-U0", "origin/main", branch)
        self.assertEqual(changes.count("\n+\t") + changes.count("\n+local"), 3)
        self.assertIn('+local version = ZOI.VERSION or "1.0.1"', changes)
        self.assertIn('+\trevision = "1"', changes)
        self.assertIn(sha(b"alpha 1.0.1"), changes)
        self.assertIn("gpgsig", self.run_git("cat-file", "commit", branch))
        self.assertEqual(self.run_git("log", "-1", "--format=%s", branch), "PKGS(alpha): Update to 1.0.1")
        request, dashboard = self.calls
        self.assertEqual(request[1], "merge_requests")
        self.assertNotIn("merge_when_pipeline_succeeds", request[2])
        self.assertEqual(dashboard[:2], ("PUT", "issues/2"))
        self.assertEqual(
            dashboard[2]["description"].split("\n"),
            [line("core/alpha", note="!12 is open"), line("core/beta", box=" ")],
        )

    def test_moved_on(self):
        self.recipe("alpha", "1.0.0.5")
        self.run_git("commit", "-q", "-am", "by hand")
        self.run_git("push", "-q", "origin", "main")
        u.open_requests(self.data, self.config)
        self.assertNotIn("merge_requests", [c[1] for c in self.calls])

    def test_tampered(self):
        def tamper(change):
            data = copy.deepcopy(self.data)
            change(data["updates"][0], data["updates"][0]["changes"][0])
            with self.assertRaises((RuntimeError, u.Problem)):
                u.open_requests(data, self.config)
            self.assertEqual(self.calls, [])

        for package in ("../../etc", "core/../core/alpha", "core/none", "core/alpha\n"):
            tamper(lambda x, c, p=package: (x.update(target=p, keys=[f"{p}@1.0.1"]), c.update(package=p)))
        tamper(lambda x, c: c.update(package="core/beta"))
        tamper(lambda x, c: x.update(target="group:$(id)"))
        for version in ('1.1" .. x .. "', "1.0.0", "1.1 [major]", "2.0\n"):
            tamper(lambda x, c, v=version: (c.update(new=v), x.update(keys=[f"core/alpha@{v}"])))
        for pair in (["version", "xversio"], ["a" * 128, "b" * 127], ["a" * 128, '"' * 128], ["ab", "cd"]):
            tamper(lambda x, c, p=pair: c.update(hashes=[p]))
        tamper(lambda x, c: c["files"][0].update(url="https://x/`\n/merge"))
        tamper(lambda x, c: c["files"][0].update(same="Arch](https://x)"))
        # Another version or package than the ticked one.
        tamper(lambda x, c: c.update(new="2.0.0"))
        tamper(lambda x, c: x.update(keys=["core/beta@1.0.1"]))
        tamper(lambda x, c: x.update(keys=[]))


class Plan(Base):
    def test_order_and_dependents(self):
        use = 'dependencies({{ "zoi:@core/{}" }})\nfunction test()\nend\n'
        for name, needs in (("alpha", "beta"), ("gamma", "alpha")):
            path = self.root / "core" / name / f"{name}.pkg.lua"
            path.write_text(path.read_text() + use.format(needs))
        (self.root / "index").mkdir()
        row = {"path": "core/gamma/gamma.pkg.lua", "archives": {"": {"size": [5, 9]}, "x": None}}
        (self.root / "index/linux-amd64.jsonl").write_text(json.dumps(row) + "\n")
        with mock.patch("builtins.print") as out:
            u.plan(["core/alpha/alpha.pkg.lua", "core/beta/beta.pkg.lua"], self.config)
        lines = [" ".join(map(str, c.args)) for c in out.call_args_list]
        self.assertEqual(
            lines,
            [
                "package pure core/beta/beta.pkg.lua",
                "package with core/alpha/alpha.pkg.lua",
                "dependent with core/gamma/gamma.pkg.lua",
            ],
        )


if __name__ == "__main__":
    unittest.main()
