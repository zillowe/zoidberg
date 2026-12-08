local version = ZOI.VERSION or "3.1.0"
local sha512 = "a1a5127a69b128ad67b7c0c6bc0c7e4ec83accd918c385f5bd3e7d9dcc76eedfd3aaa4699434ebdda3bf654f5ee3f92a402b2cdbe3449ed6bde79027ef009160"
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
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "sphinx_rtd_theme-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.pythonhosted.org/packages/source/s/sphinx-rtd-theme/sphinx_rtd_theme-$VER.tar.gz" \
			-o "sphinx_rtd_theme-$VER.tar.gz"
		echo "$SHA512  sphinx_rtd_theme-$VER.tar.gz" | sha512sum -c -
		tar -xf "sphinx_rtd_theme-$VER.tar.gz"
		# As Arch Linux: drop the upper bound on docutils.
		sed -i 's/docutils >0.18,<0.23/docutils >0.18/' "$TOP/setup.cfg"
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
	zlicense("sphinx_rtd_theme-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/sphinx_rtd_theme-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end
