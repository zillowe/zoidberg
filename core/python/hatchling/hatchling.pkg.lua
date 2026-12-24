local version = ZOI.VERSION or "1.33.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "e5bf8b63b80cb49776571a5e3a5161017035dfbc66dac4cc8c4a6b5854ca76aeca84536318dc76484b1e625e048ffaa4f4d3f17c6157c79bf56ef515b971a116"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "hatchling",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Modern, extensible Python build backend",
	website = "https://hatch.pypa.io/",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The hatchling developers",
		website = "https://hatch.pypa.io/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "hatchling" },
		hints = { dnf = "python3-hatchling", pacman = "python-hatchling" },
	},
	tags = { "python", "library", "build-tool", "packaging" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/h/hatchling/hatchling-" .. version .. ".tar.gz",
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
					"zoi:@core/python/editables",
					"zoi:@core/python/packaging",
					"zoi:@core/python/pathspec",
					"zoi:@core/python/pluggy",
					"zoi:@core/python/trove-classifiers",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/editables",
			"zoi:@core/python/packaging",
			"zoi:@core/python/pathspec",
			"zoi:@core/python/pluggy",
			"zoi:@core/python/tomlkit",
			"zoi:@core/python/trove-classifiers",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/tomlkit",
		},
	},
})

local src = "hatchling-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- The packaged version, and its PEP 517 backend building a wheel for a
	-- small package, with the version in its metadata.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('hatchling') == sys.argv[1], version('hatchling')
import os, tempfile, zipfile
d = tempfile.mkdtemp()
open(os.path.join(d, "pyproject.toml"), "w").write(
    '[project]\nname = "zoitest"\nversion = "1.2.3"\n')
os.makedirs(os.path.join(d, "zoitest"))
open(os.path.join(d, "zoitest", "__init__.py"), "w").write("VALUE = 42\n")
os.chdir(d)
from hatchling.build import build_wheel
whl = zipfile.ZipFile(os.path.join(d, "dist", build_wheel(os.path.join(d, "dist"))))
assert "zoitest/__init__.py" in whl.namelist()
assert "Version: 1.2.3" in whl.read("zoitest-1.2.3.dist-info/METADATA").decode()
PY
	]=],
		{ VER = version }
	)
	return true
end
