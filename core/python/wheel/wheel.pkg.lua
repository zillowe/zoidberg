local version = ZOI.VERSION or "0.48.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "5890947bc1c4dd02e73f85afddf19122c712d3e5ae67dec96562246e6ac9df7a3380a57c2bb0dde21f103622e8d71e02c36d8ba7bc2fd23c8fdab362a059f653"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "wheel",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Command line tool for manipulating wheel files",
	website = "https://github.com/pypa/wheel",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The wheel developers",
		website = "https://github.com/pypa/wheel",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "wheel" },
		hints = { dnf = "python3-wheel", pacman = "python-wheel" },
	},
	tags = { "python", "cli", "packaging" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/w/wheel/wheel-" .. version .. ".tar.gz",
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
					"zoi:@core/python/flit-core",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/packaging",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/packaging",
		},
	},
})

local src = "wheel-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- The packaged version, and a wheel written and read back (its RECORD
	-- added on close).
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('wheel') == sys.argv[1], version('wheel')
import os, tempfile
from wheel.wheelfile import WheelFile
path = os.path.join(tempfile.mkdtemp(), "zoitest-1.0-py3-none-any.whl")
with WheelFile(path, "w") as wf:
    wf.writestr("zoitest.py", "VALUE = 42\n")
with WheelFile(path) as wf:
    names = wf.namelist()
assert "zoitest.py" in names and "zoitest-1.0.dist-info/RECORD" in names, names
PY
	]=],
		{ VER = version }
	)
	return true
end
