local version = ZOI.VERSION or "1.6.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "6d1a0704a8888cc3ad5728b9c47803248e4d393eeabfde0b6a338b5cacf69ee927b618d696a8e7f491cc596771d63868b490782e2775867ef98e9bc452b36d05"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "build",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "A simple, correct Python build frontend",
	website = "https://github.com/pypa/build",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The build developers",
		website = "https://github.com/pypa/build",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "pyproject-build" },
		hints = { dnf = "python3-build", pacman = "python-build" },
	},
	tags = { "python", "cli", "build-tool", "packaging" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/b/build/build-" .. version .. ".tar.gz",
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
			"zoi:@core/python/pyproject-hooks",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/packaging",
			"zoi:@core/python/pyproject-hooks",
		},
	},
})

local src = "build-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and a wheel built for a small flit_core project
	-- (without isolation, with the system's flit_core).
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('build') == sys.argv[1], version('build')
import os, tempfile, zipfile
from build import ProjectBuilder
d = tempfile.mkdtemp()
open(os.path.join(d, "pyproject.toml"), "w").write(
    '[build-system]\nrequires = ["flit_core"]\nbuild-backend = "flit_core.buildapi"\n'
    '[project]\nname = "zoitest"\nversion = "1.0"\ndescription = "test"\n')
open(os.path.join(d, "zoitest.py"), "w").write("VALUE = 42\n")
b = ProjectBuilder(d)
assert b.build_system_requires == {"flit_core"}, b.build_system_requires
whl = b.build("wheel", os.path.join(d, "dist"))
assert "zoitest.py" in zipfile.ZipFile(whl).namelist()
PY
	]=],
		{ VER = version }
	)
	return true
end
