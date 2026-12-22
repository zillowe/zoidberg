local version = ZOI.VERSION or "0.25.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash is the sha256 PyPI publishes for
-- the sdist (its JSON API); Arch Linux builds the git tag and publishes only
-- a b2sum of the checkout. The sdist has every tracked file (package.json
-- and package-lock.json included) but not the compiled assets, which are
-- built here.
local sha256 = "d007ed48d20bc6a55440a294e3528f019ec33d8a0b129445d8a6ee41b696c706"

-- As Arch Linux's python-pydata-sphinx-theme: the Bootstrap-based Sphinx
-- theme of the PyData projects (PyGObject's documentation), a wheel built
-- with sphinx-theme-builder on the system Node.js. webpack compiles its
-- CSS and JavaScript (Bootstrap, Font Awesome) from the npm packages
-- upstream's lockfile pins, and pybabel its translations. Upstream's tests
-- need pytest-regressions and a browser; test() builds a page with it.

metadata({
	name = "pydata-sphinx-theme",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Bootstrap-based Sphinx theme from the PyData community",
	website = "https://pydata-sphinx-theme.readthedocs.io/",
	git = "https://github.com/pydata/pydata-sphinx-theme",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The PyData community",
		website = "https://pydata.org/",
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
			dnf = "python3-pydata-sphinx-theme",
			pacman = "python-pydata-sphinx-theme",
			apt = "python3-pydata-sphinx-theme",
		},
	},
	tags = { "python", "documentation", "sphinx", "theme" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pydata-sphinx-theme/pydata_sphinx_theme-"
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
					"zoi:@core/nodejs",
					"zoi:@core/nodejs:npm",
					"zoi:@core/python",
					"zoi:@core/python/babel",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@main/python/nodeenv",
					"zoi:@main/python/sphinx-theme-builder",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/babel",
			"zoi:@core/python/docutils",
			"zoi:@core/python/jinja2",
			"zoi:@core/python/pygments",
			"zoi:@core/python/requests",
			"zoi:@core/python/sphinx",
			"zoi:@core/python/typing-extensions",
			"zoi:@main/python/accessible-pygments",
			"zoi:@main/python/beautifulsoup4",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/docutils",
			"zoi:@core/python/jinja2",
			"zoi:@core/python/pygments",
			"zoi:@core/python/requests",
			"zoi:@core/python/sphinx",
			"zoi:@core/python/typing-extensions",
			"zoi:@main/python/accessible-pygments",
			"zoi:@main/python/beautifulsoup4",
		},
	},
})

local src = "pydata_sphinx_theme-" .. version

function prepare()
	-- The npm packages that compile the theme's assets (webpack, Sass,
	-- Bootstrap, Font Awesome), exactly as upstream's package-lock.json pins
	-- them (each with its integrity hash), without install scripts and
	-- without the optional fsevents (macOS only). The nodeenv is the one
	-- sphinx-theme-builder creates, on the system Node.js (as Arch Linux:
	-- STB_USE_SYSTEM_NODE, the declared Node.js version set to the system's);
	-- with node_modules present and newer than package.json, the build only
	-- runs webpack (and pybabel for the translations), offline.
	sh.run(
		[[
		cd "$SRC"
		node="$(node --version)"
		sed -i "s/^node-version = .*/node-version = \"${node#v}\"/" pyproject.toml
		python -m nodeenv --node=system --prebuilt --clean-src .nodeenv
		npm ci --ignore-scripts --omit=optional --no-audit --no-fund \
			--cache "$PWD/../npm-cache"
		touch node_modules
	]],
		{ SRC = src }
	)
end

function build()
	sh.run(
		[[
		cd "$SRC"
		STB_USE_SYSTEM_NODE=true python -m build --wheel --no-isolation --skip-dependency-check
	]],
		{ SRC = src }
	)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- A one-page Sphinx project built with the staged theme.
	sh.run([=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		t="$(mktemp -d)"
		printf 'project = "zoi"\nhtml_theme = "pydata_sphinx_theme"\n' > "$t/conf.py"
		printf 'Probe\n=====\n\nHello.\n' > "$t/index.rst"
		PYTHONPATH="$site" python3 -m sphinx -q -b html "$t" "$t/html"
		grep -q Hello "$t/html/index.html"
		grep -q "pydata-sphinx-theme.css" "$t/html/index.html"
		test -n "$(find "$site/pydata_sphinx_theme/locale" -name sphinx.mo -print -quit)"
		rm -r "$t"
	]=])
	return true
end
