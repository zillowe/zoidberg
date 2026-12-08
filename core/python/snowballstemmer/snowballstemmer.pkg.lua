local version = ZOI.VERSION or "3.2.1"
local sha512 = "e492ea5e800775e492e66b45ef1080db025db72eff149001023842e56297b317f6430ac9f7fcd9e5c24a5d966cd890c009c764d4c5b48837526ee866a9f0ab92"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "snowballstemmer",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "This package provides 36 stemmers for 34 languages generated from Snowball algorithms",
	website = "https://github.com/snowballstem/snowball",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The snowballstemmer developers",
		website = "https://github.com/snowballstem/snowball",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "text", "stemming" },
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
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "snowballstemmer-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.pythonhosted.org/packages/source/s/snowballstemmer/snowballstemmer-$VER.tar.gz" \
			-o "snowballstemmer-$VER.tar.gz"
		echo "$SHA512  snowballstemmer-$VER.tar.gz" | sha512sum -c -
		tar -xf "snowballstemmer-$VER.tar.gz"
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
	zlicense("snowballstemmer-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/snowballstemmer-"$VER".dist-info/METADATA
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c "import snowballstemmer"
	]],
		opts
	)
	return true
end
