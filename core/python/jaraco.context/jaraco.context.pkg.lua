local version = ZOI.VERSION or "6.1.2"
local sha512 = "2aac4b3263685e73121b2f4bb2a059a8175544c71fdda0a28e26565090ced8c4e0b3e238e6aed32caa21512f228a06b4b576ec6d8335f71629800be149248d82"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "jaraco.context",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Useful decorators and context managers",
	website = "https://github.com/jaraco/jaraco.context",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The jaraco.context developers",
		website = "https://github.com/jaraco/jaraco.context",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "utilities" },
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
			"https://files.pythonhosted.org/packages/source/j/jaraco.context/jaraco_context-$VER.tar.gz" \
			-o "jaraco_context-$VER.tar.gz"
		echo "$SHA512  jaraco_context-$VER.tar.gz" | sha512sum -c -
		tar -xf "jaraco_context-$VER.tar.gz"
		patch -d "jaraco_context-$VER" -Np1 -i "$PKGLUADIR/patches/0001-drop-coherent-licensed.patch"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "jaraco_context-$VER"
		python -m build --wheel --no-isolation
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "jaraco_context-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("jaraco_context-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/jaraco_context-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end
