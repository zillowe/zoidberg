local version = ZOI.VERSION or "0.3.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash is the sha256 PyPI publishes for
-- the sdist (its JSON API).
local sha256 = "40b4bc2275b04d76781722c2e597770159e512f166986e1ceca1580a693f27bb"

-- The build backend Sphinx themes (Furo, the PyData theme) build their wheels
-- with: it runs the theme's webpack pipeline in a nodeenv, then packs the
-- compiled assets. As Arch Linux's python-sphinx-theme-builder, but 0.3.2
-- (Arch keeps 0.2.0b2): the PyData theme requires >= 0.3.2, which adds
-- diagnostic. The optional CLI (build, click, sphinx-autobuild) is not
-- packaged. Upstream's tests need pytest plugins not packaged; test()
-- imports the backend.

metadata({
	name = "sphinx-theme-builder",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Python build backend for Sphinx themes",
	website = "https://sphinx-theme-builder.readthedocs.io/",
	git = "https://github.com/pradyunsg/sphinx-theme-builder",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Pradyun Gedam",
		website = "https://github.com/pradyunsg",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = {
			dnf = "python3-sphinx-theme-builder",
			pacman = "python-sphinx-theme-builder",
		},
	},
	tags = { "python", "documentation", "sphinx", "build" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/sphinx-theme-builder/sphinx_theme_builder-"
				.. version
				.. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/python/flit-core",
					"zoi:@core/python/installer",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/packaging",
			"zoi:@core/python/pyproject-metadata",
			"zoi:@core/python/setuptools",
			"zoi:@main/python/diagnostic",
			"zoi:@main/python/nodeenv",
			"zoi:@main/python/rich",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/packaging",
			"zoi:@core/python/pyproject-metadata",
			"zoi:@core/python/setuptools",
			"zoi:@main/python/diagnostic",
			"zoi:@main/python/nodeenv",
			"zoi:@main/python/rich",
		},
	},
})

local src = "sphinx_theme_builder-" .. version

function build()
	-- (flit_core 4 builds it too; the project asks for an older one.)
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('sphinx-theme-builder') == sys.argv[1], version('sphinx-theme-builder')
import sphinx_theme_builder
for hook in ("build_wheel", "build_sdist", "get_requires_for_build_wheel"):
    assert callable(getattr(sphinx_theme_builder, hook)), hook
from sphinx_theme_builder._internal.nodejs import _NODEENV_DIR
assert _NODEENV_DIR == ".nodeenv"
PY
	]=],
		{ VER = version }
	)
	return true
end
