local version = ZOI.VERSION or "2026.6"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "44e6453347143661842b605a3a02a08d007d40c1f749406d973ff919927c267de20bad69acfe558aa795f7e26eee628423533204f320b570cc535acfe32e6df5"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "pytz",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "World timezone definitions, modern and historical",
	website = "https://pythonhosted.org/pytz",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The pytz developers",
		website = "https://pythonhosted.org/pytz",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "timezone" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pytz/pytz-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, TOP = "pytz-" .. version } }
local src = "pytz-" .. version

function prepare()
	cmd(
		[[
		patch -d "$TOP" -Np2 -i "$PKGLUADIR/patches/0001-use-the-system-zoneinfo.patch"
		# As Arch Linux: use the system time zone data (@core/tzdata).
		rm -r "$TOP/pytz/zoneinfo"
	]],
		opts
	)
end

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- The packaged version, and time zones read from the system zoneinfo (as
	-- Arch Linux; the bundled copy is removed): a summer and a winter offset.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('pytz') == sys.argv[1], version('pytz')
import datetime
import pytz
tz = pytz.timezone("Europe/Berlin")
assert tz.localize(datetime.datetime(2026, 7, 1)).utcoffset() == datetime.timedelta(hours=2)
assert tz.localize(datetime.datetime(2026, 12, 18)).utcoffset() == datetime.timedelta(hours=1)
assert "Europe/Berlin" in pytz.all_timezones_set
PY
	]=],
		{ VER = version }
	)
	return true
end
