local version = ZOI.VERSION or "4.2.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "c1f9d4144499fa9e69567c54ca20439d21fc42705eb019c3dfd8e1ff08b56d52d0641dd65f7cd3fb42f8d7b994380371c2f27c0a4a8794b34ed1ad8354e2bdb5"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "flit-core",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Distribution-building parts of Flit. See flit package for more information",
	website = "https://github.com/pypa/flit",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The flit_core developers",
		website = "https://github.com/pypa/flit",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "build-tool", "packaging" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/f/flit_core/flit_core-" .. version .. ".tar.gz",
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
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
		},
	},
})

local src = "flit_core-" .. version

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
assert version('flit-core') == sys.argv[1], version('flit-core')
import os, tempfile, zipfile
from flit_core import buildapi
d = tempfile.mkdtemp()
open(os.path.join(d, "pyproject.toml"), "w").write(
    '[project]\nname = "zoitest"\nversion = "1.0"\ndescription = "test"\n')
open(os.path.join(d, "zoitest.py"), "w").write("VALUE = 42\n")
os.chdir(d)
os.mkdir("dist")
whl = buildapi.build_wheel(os.path.join(d, "dist"))
names = zipfile.ZipFile(os.path.join(d, "dist", whl)).namelist()
assert "zoitest.py" in names, names
PY
	]=],
		{ VER = version }
	)
	return true
end
