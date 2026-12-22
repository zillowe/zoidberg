local version = ZOI.VERSION or "0.5.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "83f61526d8a20f70b0de63a5bad89ed4ae4f3cf5cd589f1a1e2e91f08f4d45a05acf780a4cf3703d4490ab93c9c9bb18c11d3170b8011c2254aab0334940ab2d"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "sphinx-copybutton",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Add a copy button to each of your code cells",
	website = "https://github.com/executablebooks/sphinx-copybutton",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The sphinx-copybutton developers",
		website = "https://github.com/executablebooks/sphinx-copybutton",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "sphinx", "documentation" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/sphinx-copybutton/sphinx-copybutton-" .. version .. ".tar.gz",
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
			"zoi:@core/python/sphinx",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/sphinx",
		},
	},
})

local src = "sphinx-copybutton-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, its Sphinx extension, and the static files it
	-- adds to pages.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('sphinx-copybutton') == sys.argv[1], version('sphinx-copybutton')
import os
import sphinx_copybutton as m
assert callable(m.setup)
files = [f for _, _, fs in os.walk(os.path.dirname(m.__file__)) for f in fs]
assert any(f.startswith("copybutton") and f.endswith(".css") for f in files), files
PY
	]=],
		{ VER = version }
	)
	return true
end
