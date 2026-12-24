local version = ZOI.VERSION or "84.2.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "9e4c9a9ec45c69abe6f8953b6c6490eb1ffe2aea9a666beab45bdd7d5e2acbb2dbfddf6d7797c01c3e5a47b10bee519c029587fb45000ebb5c5b72468498ef0b"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "setuptools",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Most extensible Python build backend with support for C/C++ extension modules",
	website = "https://github.com/pypa/setuptools",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The setuptools developers",
		website = "https://github.com/pypa/setuptools",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "build-tool", "packaging" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/setuptools/setuptools-" .. version .. ".tar.gz",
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
					"zoi:@core/python/jaraco.collections",
					"zoi:@core/python/jaraco.functools",
					"zoi:@core/python/jaraco.text",
					"zoi:@core/python/more-itertools",
					"zoi:@core/python/packaging",
					"zoi:@core/python/platformdirs",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/jaraco.collections",
			"zoi:@core/python/jaraco.functools",
			"zoi:@core/python/jaraco.text",
			"zoi:@core/python/more-itertools",
			"zoi:@core/python/packaging",
			"zoi:@core/python/platformdirs",
			"zoi:@core/python/wheel",
		},
	},
})

local src = "setuptools-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and its PEP 517 backend building a wheel for a
	-- small project.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('setuptools') == sys.argv[1], version('setuptools')
import os, tempfile, zipfile
d = tempfile.mkdtemp()
open(os.path.join(d, "pyproject.toml"), "w").write(
    '[project]\nname = "zoitest"\nversion = "1.0"\n[tool.setuptools]\npy-modules = ["zoitest"]\n')
open(os.path.join(d, "zoitest.py"), "w").write("VALUE = 42\n")
os.chdir(d)
from setuptools import build_meta
whl = build_meta.build_wheel(os.path.join(d, "dist"))
assert "zoitest.py" in zipfile.ZipFile(os.path.join(d, "dist", whl)).namelist()
PY
	]=],
		{ VER = version }
	)
	return true
end
