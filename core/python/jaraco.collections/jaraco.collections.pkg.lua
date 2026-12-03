local version = ZOI.VERSION or "5.1.0"
local sha512 = "b03b247657ad25df0b86ad125728e37c8123fdd1834adfc16c7e41fb9c31b9d4c1b168ed40614b965caafc7dd55fd14bba8c355648c8b5cca13b50736bc32883"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "jaraco.collections",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Collection objects similar to those in stdlib by jaraco",
	website = "https://github.com/jaraco/jaraco.collections",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The jaraco.collections developers",
		website = "https://github.com/jaraco/jaraco.collections",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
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
					"zoi:@core/python/setuptools-scm",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/jaraco.text",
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
			"https://files.pythonhosted.org/packages/source/j/jaraco.collections/jaraco_collections-$VER.tar.gz" \
			-o "jaraco_collections-$VER.tar.gz"
		echo "$SHA512  jaraco_collections-$VER.tar.gz" | sha512sum -c -
		tar -xf "jaraco_collections-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "jaraco_collections-$VER"
		python -m build --wheel --no-isolation
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "jaraco_collections-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("jaraco_collections-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/jaraco_collections-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end
