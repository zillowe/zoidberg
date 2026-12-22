local version = ZOI.VERSION or "4.0.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"c6ac60226df0b4901a4eb2a24eb317b2ac0745a841824e7426eda8dbf78e2e877a1834b8dbeb73f5637146b13ace1947d042931669436b25f4b5d5a1eedbd250"
-- GitHub's archive of the 4.0.0 tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Arch Linux builds the same tag from git.

-- As Arch Linux's python-dateutil (strictyaml parses dates with it): a
-- wheel built with hatchling (hatch-vcs told the version) and installed
-- with installer. Time zones come from the system's zoneinfo (tzdata), as
-- in Arch and Alpine Linux, rather than the tzdata Python package upstream
-- lists.
--
-- Upstream's tests need freezegun, not packaged; test() parses dates,
-- computes relative deltas and recurrences, and loads a time zone with the
-- staged module.

metadata({
	name = "python-dateutil",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Extensions to the standard Python datetime module",
	website = "https://github.com/dateutil/dateutil",
	git = "https://github.com/dateutil/dateutil",
	license = "BSD-3-Clause AND Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Gustavo Niemeyer, Paul Ganssle and contributors",
		website = "https://github.com/dateutil/dateutil",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-dateutil", pacman = "python-dateutil", apt = "python3-dateutil" },
	},
	tags = { "python", "library", "datetime" },
	sources = {
		{
			url = "https://github.com/dateutil/dateutil/archive/refs/tags/" .. version .. ".tar.gz",
			name = "python-dateutil-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gzip",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/hatch-fancy-pypi-readme",
					"zoi:@core/python/hatch-vcs",
					"zoi:@core/python/hatchling",
					"zoi:@core/python/installer",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/tzdata",
		},
	},
})

local src = "dateutil-" .. version

function build()
	sh.run(
		[[
		export SETUPTOOLS_SCM_PRETEND_VERSION="$VER"
		cd "$SRC" && python -m build --wheel --no-isolation
	]],
		{ SRC = src, VER = version }
	)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from datetime import datetime
from importlib.metadata import version
from dateutil import parser, rrule, tz
from dateutil.relativedelta import relativedelta
d = parser.parse('2026-01-31T10:00:00')
assert d + relativedelta(months=1) == datetime(2026, 2, 28, 10)
assert len(list(rrule.rrule(rrule.DAILY, count=3, dtstart=d))) == 3
assert tz.gettz('Europe/Berlin') is not None
assert version('python-dateutil') == VER, version('python-dateutil')]==]

function test()
	-- The staged module parses a date, adds a month, expands a recurrence and
	-- loads a zone.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		python3 -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
