local version = ZOI.VERSION or "2025.12.19"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash is the sha256 PyPI publishes for
-- the sdist (its JSON API); Arch Linux builds the signed git tag and
-- publishes only a b2sum of the checkout. The sdist has every tracked file
-- (package.json and package-lock.json included) but not the compiled CSS
-- and JavaScript, which are built here.
local sha256 = "188d1f942037d8b37cd3985b955839fea62baa1730087dc29d157677c857e2a7"

-- As Arch Linux's python-sphinx-furo: the clean, customisable Sphinx theme
-- (blueprint-compiler's and xdg-desktop-portal's documentation), a wheel
-- built with sphinx-theme-builder on the system Node.js. webpack and Sass
-- compile its CSS and JavaScript from the npm packages upstream's lockfile
-- pins. Upstream has no tests; test() builds a page with the theme.

metadata({
	name = "furo",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Clean customizable documentation theme for Sphinx",
	website = "https://pradyunsg.me/furo/",
	git = "https://github.com/pradyunsg/furo",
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
			dnf = "python3-furo",
			pacman = "python-sphinx-furo",
			apt = "furo",
		},
	},
	tags = { "python", "documentation", "sphinx", "theme" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/f/furo/furo-"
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
			"zoi:@core/python/pygments",
			"zoi:@core/python/sphinx",
			"zoi:@main/python/accessible-pygments",
			"zoi:@main/python/beautifulsoup4",
			"zoi:@main/python/sphinx-basic-ng",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/pygments",
			"zoi:@core/python/sphinx",
			"zoi:@main/python/accessible-pygments",
			"zoi:@main/python/beautifulsoup4",
			"zoi:@main/python/sphinx-basic-ng",
		},
	},
})

local src = "furo-" .. version

function prepare()
	-- The npm packages that compile the theme's CSS and JavaScript (webpack,
	-- Sass, PostCSS), exactly as upstream's package-lock.json pins them (each
	-- with its integrity hash), without install scripts and without the
	-- optional @parcel/watcher (prebuilt native code that Sass only uses for
	-- --watch). The nodeenv is the one sphinx-theme-builder creates, on the
	-- system Node.js (as Arch Linux: STB_USE_SYSTEM_NODE, the declared Node.js
	-- version set to the system's); with node_modules present and newer than
	-- package.json, the build only runs webpack, offline.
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
		printf 'project = "zoi"\nhtml_theme = "furo"\n' > "$t/conf.py"
		printf 'Probe\n=====\n\nHello.\n' > "$t/index.rst"
		PYTHONPATH="$site" python3 -m sphinx -q -b html "$t" "$t/html"
		grep -q Hello "$t/html/index.html"
		grep -q "furo.css" "$t/html/index.html"
		test -s "$site/furo/theme/furo/static/styles/furo.css"
		test -s "$site/furo/theme/furo/static/scripts/furo.js"
		rm -r "$t"
	]=])
	return true
end
