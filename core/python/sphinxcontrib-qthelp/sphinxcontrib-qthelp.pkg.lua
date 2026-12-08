local version = ZOI.VERSION or "2.0.0"
local sha512 = "d551559a6f0fddf61ea24ce067e28a6bb8a61dda1f62e3a2531e43c8ec8059eb819b6a37f912425832c1b0f8dc4b830614240c38abca8a04b31ebb0ded59ec4d"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "sphinxcontrib-qthelp",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Sphinxcontrib-qthelp is a sphinx extension which outputs QtHelp documents",
	website = "https://github.com/sphinx-doc/sphinxcontrib-qthelp",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The sphinxcontrib-qthelp developers",
		website = "https://github.com/sphinx-doc/sphinxcontrib-qthelp",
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
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "sphinxcontrib_qthelp-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.pythonhosted.org/packages/source/s/sphinxcontrib-qthelp/sphinxcontrib_qthelp-$VER.tar.gz" \
			-o "sphinxcontrib_qthelp-$VER.tar.gz"
		echo "$SHA512  sphinxcontrib_qthelp-$VER.tar.gz" | sha512sum -c -
		tar -xf "sphinxcontrib_qthelp-$VER.tar.gz"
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
	zlicense("sphinxcontrib_qthelp-" .. version .. "/LICENCE.rst")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/sphinxcontrib_qthelp-"$VER".dist-info/METADATA
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c "import sphinxcontrib.qthelp"
	]],
		opts
	)
	return true
end
