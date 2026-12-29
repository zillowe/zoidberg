#!/usr/bin/env python3
"""Tests of older-builds.py with a registry of its own, without a network.

Usage: python3 -I scripts/test_older_builds.py   (needs git and zstd)
"""

import contextlib
import hashlib
import importlib.util
import io
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
SPEC = importlib.util.spec_from_file_location(
    "older", Path(__file__).with_name("older-builds.py")
)
older = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(older)

PLATFORM = "linux-amd64"
PATH = "main/abc/abc.pkg.lua"


class OlderBuilds(unittest.TestCase):
    def setUp(self):
        self.work = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.work)
        self.addCleanup(os.chdir, os.getcwd())
        self.root = self.work / "registry"
        (self.root / "main/abc").mkdir(parents=True)
        (self.root / "index").mkdir()
        os.chdir(self.root)
        self.git("init", "-q")
        # What is published: URL to content. An address in `broken` fails.
        self.web = {}
        self.broken = set()
        self.versions = set()
        self.addCleanup(setattr, older, "get", older.get)
        older.get = self.get

    def git(self, *args):
        who = ["-c", "user.name=t", "-c", "user.email=t@example.com"]
        subprocess.run(["git", *who, "-c", "commit.gpgsign=false", *args], check=True)

    def get(self, url, tries=4):
        if "/packages?" in url:
            if "list" in self.broken:
                raise OSError("busy")
            first = url.endswith("&page=1")
            found = [{"name": "main.abc", "version": v} for v in self.versions]
            return json.dumps(found if first else []).encode()
        if url in self.broken:
            raise OSError("busy")
        return self.web.get(url)

    def url(self, version, ext):
        name = f"abc-{version}-{PLATFORM}{ext}"
        return f"{older.PUBLIC}/main.abc/{version}/{name}"

    def push(self, version, published=True, text=""):
        """Commits the recipe of `version`, then makes and commits the index,
        as Zoi and then the script make it. Returns the index entry."""
        recipe = f'metadata({{ name = "abc", version = "{version}" }}) {text}\n'
        Path(PATH).write_text(recipe)
        self.git("add", PATH)
        self.git("commit", "-qm", version)
        return self.index(version, published, recipe)

    def index(self, version, published, recipe):
        before = self.work / "before"
        shutil.rmtree(before, ignore_errors=True)
        shutil.copytree("index", before)
        number, revision = version.rsplit("-", 1)
        archive = None
        if published:
            self.versions.add(version)
            archive = {
                "name": f"abc-{version}-{PLATFORM}.zpa",
                "hash": hashlib.sha512(version.encode()).hexdigest(),
                "size": [100, 300],
            }
        entry = {
            "path": PATH,
            "recipe": "sha512-" + hashlib.sha512(recipe.encode()).hexdigest(),
            "package": {
                "name": "abc",
                "repo": "main",
                "version": number,
                "revision": revision,
            },
            "archives": {"": archive},
        }
        header = {"format": 1, "platform": PLATFORM}
        index = Path(f"index/{PLATFORM}.jsonl")
        index.write_text("".join(json.dumps(x) + "\n" for x in (header, entry)))
        out = self.work / "out"
        out.mkdir(exist_ok=True)
        with contextlib.redirect_stdout(io.StringIO()):
            older.update(PLATFORM, out, before, older.listed_versions())
        header, entry = map(json.loads, index.read_text().splitlines())
        self.listed = {}
        if "versions" in header:
            named = header["versions"]
            content = (out / named["url"].rsplit("/", 1)[1]).read_bytes()
            self.assertEqual(len(content), named["size"])
            self.assertEqual(hashlib.sha512(content).hexdigest(), named["sha512"])
            self.web[named["url"]] = content
            self.list_url = named["url"]
            text = subprocess.run(
                ["zstd", "-dcq"], input=content, check=True, stdout=subprocess.PIPE
            ).stdout
            self.listed = {
                b["version"]: b for b in json.loads(text)["packages"][0]["builds"]
            }
        self.git("add", "index")
        self.git("commit", "-qm", "index", "--allow-empty")
        return entry

    def test_builds_are_listed_while_they_are_published(self):
        self.push("1.18-1")
        self.assertEqual(self.listed, {})
        self.push("1.19-1")
        self.push("1.20-1")
        self.assertEqual(list(self.listed), ["1.19-1", "1.18-1"])
        self.assertIn('"1.18-1"', self.listed["1.18-1"]["recipe"])
        self.versions.discard("1.18-1")
        self.push("1.21-1")
        self.assertEqual(list(self.listed), ["1.20-1", "1.19-1"])

    def test_nothing_goes_when_gitlab_does_not_answer(self):
        self.push("1.18-1")
        self.push("1.19-1")
        self.versions.clear()
        self.broken.add("list")
        self.push("1.20-1")
        self.assertEqual(list(self.listed), ["1.19-1", "1.18-1"])

    def test_without_a_list_the_history_tells(self):
        self.push("1.9-1")
        self.push("1.10-1")
        self.push("1.11-1")
        del self.web[self.list_url]
        self.push("1.12-1")
        self.assertEqual(list(self.listed), ["1.11-1", "1.10-1", "1.9-1"])

    def test_builds_of_the_history_are_not_listed_unasked(self):
        self.push("1.18-1")
        self.broken.add("list")
        self.push("1.19-1")
        self.assertEqual(self.listed, {})
        self.broken.clear()
        self.push("1.20-1")
        self.assertEqual(list(self.listed), ["1.19-1", "1.18-1"])

    def test_the_last_published_build_stays_until_the_newest_is_there(self):
        self.assertNotIn("previous", self.push("1.19-1"))
        for version in ("1.20-1", "1.21-1"):
            entry = self.push(version, published=False)
            self.assertEqual(entry["previous"]["version"], "1.19-1")
        entry = self.index("1.21-1", True, Path(PATH).read_text())
        self.assertNotIn("previous", entry)

    def test_a_recipe_with_files_next_to_it_is_left_out(self):
        self.push("1.19-1", text='INCLUDE("more.lua")')
        self.push("1.20-1")
        self.assertEqual(self.listed, {})

    def test_deltas_are_chained(self):
        self.push("1.18-1")
        # Made before the pipeline said what from.
        self.web[self.url("1.19-1", ".zdelta.size")] = b"20\n"
        self.push("1.19-1")
        self.web[self.url("1.20-1", ".zdelta.size")] = b"10\nfrom: 1.19-1\n"
        self.broken.add(self.url("1.20-1", ".zdelta.size"))
        self.assertNotIn("deltas", self.push("1.20-1")["archives"][""])
        # Asked again the next time.
        self.broken.clear()
        entry = self.index("1.20-1", True, Path(PATH).read_text())
        self.assertEqual(
            entry["archives"][""]["deltas"],
            [
                {"from": "1.19-1", "to": "1.20-1", "size": 10},
                {"from": "1.18-1", "to": "1.19-1", "size": 20},
            ],
        )
        self.push("1.21-1")
        self.assertEqual(self.listed["1.20-1"]["archives"][""]["deltas"][0]["size"], 10)

    def test_versions_sort_as_in_zoi(self):
        ordered = ["1.0~rc1-1", "1.0-1", "1.0-2", "1.0.a-1", "1.0.1-1", "1.10-1"]
        ordered += ["20260512_3.1-1", "1_0.9-1"]
        self.assertEqual(sorted(reversed(ordered), key=older.order), ordered)


if __name__ == "__main__":
    unittest.main()
