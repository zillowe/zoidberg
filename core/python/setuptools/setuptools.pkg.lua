local version = ZOI.VERSION or "84.2.1"
local sha512 = "9e4c9a9ec45c69abe6f8953b6c6490eb1ffe2aea9a666beab45bdd7d5e2acbb2dbfddf6d7797c01c3e5a47b10bee519c029587fb45000ebb5c5b72468498ef0b"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "setuptools",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Most extensible Python build backend with support for C/C++ extension modules",
	website = "https://github.com/pypa/setuptools",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The setuptools developers",
		website = "https://github.com/pypa/setuptools",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "build-tool", "packaging" },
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
					"zoi:@core/python/jaraco.collections",
					"zoi:@core/python/jaraco.functools",
					"zoi:@core/python/jaraco.text",
					"zoi:@core/python/more-itertools",
					"zoi:@core/python/packaging",
					"zoi:@core/python/platformdirs",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/jaraco.collections",
			"zoi:@core/python/jaraco.functools",
			"zoi:@core/python/jaraco.text",
			"zoi:@core/python/more-itertools",
			"zoi:@core/python/packaging",
			"zoi:@core/python/platformdirs",
			"zoi:@core/python/wheel",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.pythonhosted.org/packages/source/s/setuptools/setuptools-$VER.tar.gz" \
			-o "setuptools-$VER.tar.gz"
		echo "$SHA512  setuptools-$VER.tar.gz" | sha512sum -c -
		tar -xf "setuptools-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "setuptools-$VER"
		python -m build --wheel --no-isolation
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "setuptools-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("setuptools-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/setuptools-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end
