local version = ZOI.VERSION or "9.2.0"
local sha512 = "12f0339ca56893e2eb66c18816cb38e52eb5631053ce45693b8d9ee03e9d1249bf3a19c92cb3b4c3826615338582445600721755a2c449d85c78905073d7e14e"
-- Upstream does not sign releases. The hash matches Gentoo's Manifest
-- for the same GitHub archive.
-- Built from the git tag, as Arch Linux and Gentoo do.

metadata({
	name = "sphinx",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Python documentation generator",
	website = "https://www.sphinx-doc.org/",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The sphinx developers",
		website = "https://www.sphinx-doc.org/",
	},
	bins = { "sphinx-apidoc", "sphinx-autogen", "sphinx-build", "sphinx-quickstart" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "sphinx-build" },
		hints = { dnf = "python3-sphinx", pacman = "python-sphinx" },
	},
	tags = { "python", "cli", "documentation", "sphinx" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/flit-core",
					"zoi:@core/python/alabaster",
					"zoi:@core/python/babel",
					"zoi:@core/python/docutils",
					"zoi:@core/python/imagesize",
					"zoi:@core/python/jinja2",
					"zoi:@core/python/packaging",
					"zoi:@core/python/pygments",
					"zoi:@core/python/requests",
					"zoi:@core/python/roman-numerals",
					"zoi:@core/python/snowballstemmer",
					"zoi:@core/python/sphinxcontrib-applehelp",
					"zoi:@core/python/sphinxcontrib-devhelp",
					"zoi:@core/python/sphinxcontrib-htmlhelp",
					"zoi:@core/python/sphinxcontrib-jsmath",
					"zoi:@core/python/sphinxcontrib-qthelp",
					"zoi:@core/python/sphinxcontrib-serializinghtml",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/alabaster",
			"zoi:@core/python/babel",
			"zoi:@core/python/docutils",
			"zoi:@core/python/imagesize",
			"zoi:@core/python/jinja2",
			"zoi:@core/python/packaging",
			"zoi:@core/python/pygments",
			"zoi:@core/python/requests",
			"zoi:@core/python/roman-numerals",
			"zoi:@core/python/snowballstemmer",
			"zoi:@core/python/sphinxcontrib-applehelp",
			"zoi:@core/python/sphinxcontrib-devhelp",
			"zoi:@core/python/sphinxcontrib-htmlhelp",
			"zoi:@core/python/sphinxcontrib-jsmath",
			"zoi:@core/python/sphinxcontrib-qthelp",
			"zoi:@core/python/sphinxcontrib-serializinghtml",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "sphinx-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/sphinx-doc/sphinx/archive/v$VER.tar.gz" \
			-o "sphinx-$VER.tar.gz"
		echo "$SHA512  sphinx-$VER.tar.gz" | sha512sum -c -
		tar -xf "sphinx-$VER.tar.gz"
		# As Gentoo: no network access while building the man pages.
		sed -i -e 's:^intersphinx_mapping:disabled_&:' "$TOP/doc/conf.py"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "$TOP"
		python -m build --wheel --no-isolation --skip-dependency-check
		# The man pages, as Arch Linux builds them, with the new Sphinx.
		mkdir -p tempinstall
		python -m zipfile -e dist/*.whl tempinstall
		PYTHONPATH="$PWD/tempinstall" python -m sphinx -M man doc doc/_build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "$TOP"
		python -m installer --destdir="$ROOT" dist/*.whl
		install -D -m644 -t "$ROOT/usr/share/man/man1" doc/_build/man/sphinx-*.1
	]],
		opts
	)
	zlicense("sphinx-" .. version .. "/LICENSE.rst")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/sphinx-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end
