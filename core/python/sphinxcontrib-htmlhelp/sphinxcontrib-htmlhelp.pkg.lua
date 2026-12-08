local version = ZOI.VERSION or "2.1.0"
local sha512 = "9aa2650ed27712a94de6ea16954db952db9c4a0c5f509aba42e33c69ba46f7069e9ee01c09a31e531fd096882c0248cf72334404d717a9f35aafc22e3976530e"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "sphinxcontrib-htmlhelp",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Sphinxcontrib-htmlhelp is a sphinx extension which renders HTML help files",
	website = "https://github.com/sphinx-doc/sphinxcontrib-htmlhelp",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The sphinxcontrib-htmlhelp developers",
		website = "https://github.com/sphinx-doc/sphinxcontrib-htmlhelp",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "sphinx", "documentation" },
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "sphinxcontrib_htmlhelp-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.pythonhosted.org/packages/source/s/sphinxcontrib-htmlhelp/sphinxcontrib_htmlhelp-$VER.tar.gz" \
			-o "sphinxcontrib_htmlhelp-$VER.tar.gz"
		echo "$SHA512  sphinxcontrib_htmlhelp-$VER.tar.gz" | sha512sum -c -
		tar -xf "sphinxcontrib_htmlhelp-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "$TOP"
		python -m build --wheel --no-isolation --skip-dependency-check
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "$TOP"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("sphinxcontrib_htmlhelp-" .. version .. "/LICENCE.rst")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/sphinxcontrib_htmlhelp-"$VER".dist-info/METADATA
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c "import sphinxcontrib.htmlhelp"
	]],
		opts
	)
	return true
end
