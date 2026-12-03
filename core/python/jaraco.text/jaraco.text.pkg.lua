local version = ZOI.VERSION or "4.0.0"
local sha512 = "240c4f6f3df6916e9015479147474a43ea9e858e22821f53263c1ef42c61336c36a34baa9c7384b9d345cf42e10b7499e2efa3c85178a0c2abc47fcd82b63fb3"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "jaraco.text",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Module for text manipulation",
	website = "https://github.com/jaraco/jaraco.text",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The jaraco.text developers",
		website = "https://github.com/jaraco/jaraco.text",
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
			"zoi:@core/python/autocommand",
			"zoi:@core/python/jaraco.context",
			"zoi:@core/python/jaraco.functools",
			"zoi:@core/python/more-itertools",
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
			"https://files.pythonhosted.org/packages/source/j/jaraco.text/jaraco_text-$VER.tar.gz" \
			-o "jaraco_text-$VER.tar.gz"
		echo "$SHA512  jaraco_text-$VER.tar.gz" | sha512sum -c -
		tar -xf "jaraco_text-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "jaraco_text-$VER"
		python -m build --wheel --no-isolation
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "jaraco_text-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("jaraco_text-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/jaraco_text-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end
