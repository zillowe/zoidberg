local version = ZOI.VERSION or "3.1.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "6fc7168390e968e95eab9f12dfe6edc8345509bbfb2d131084627b836841039558c31b6e94f6029d197b703b3305e0e5bf295316f1f19b0235efa37dcd3d0335"
-- PyPI sdists are not PGP-signed. The hash matches Gentoo's Manifest.

metadata({
	name = "sphinx-rtd-theme",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Read the Docs theme for Sphinx",
	website = "https://github.com/readthedocs/sphinx_rtd_theme",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The sphinx-rtd-theme developers",
		website = "https://github.com/readthedocs/sphinx_rtd_theme",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "sphinx", "theme" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/sphinx-rtd-theme/sphinx_rtd_theme-" .. version .. ".tar.gz",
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
			"zoi:@core/python/docutils",
			"zoi:@core/python/sphinx",
			"zoi:@core/python/sphinxcontrib-jquery",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/docutils",
			"zoi:@core/python/sphinx",
			"zoi:@core/python/sphinxcontrib-jquery",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, TOP = "sphinx_rtd_theme-" .. version } }
local src = "sphinx_rtd_theme-" .. version

function prepare()
	cmd(
		[[
		# As Arch Linux: drop the upper bound on docutils.
		sed -i 's/docutils >0.18,<0.23/docutils >0.18/' "$TOP/setup.cfg"
	]],
		opts
	)
end

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, its Sphinx extension, and the theme files it
	-- ships.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('sphinx-rtd-theme') == sys.argv[1], version('sphinx-rtd-theme')
import os
import sphinx_rtd_theme as m
assert callable(m.setup)
theme = os.path.dirname(m.__file__)
for f in ("theme.conf", "layout.html"):
    assert os.path.isfile(os.path.join(theme, f)), f
PY
	]=],
		{ VER = version }
	)
	return true
end
