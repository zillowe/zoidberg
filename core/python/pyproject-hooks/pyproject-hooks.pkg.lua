local version = ZOI.VERSION or "1.3.3"
local sha512 = "02987f247af2d82729ac4814ef1a58f129496434206f65411e7dcd254a4d4d9e4d90347d70708e5e74b2a735d7995f8334fb124a8e81fcab4a10ed4c193bf29b"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "pyproject-hooks",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Wrappers to call pyproject.toml-based build backend hooks",
	website = "https://github.com/pypa/pyproject-hooks",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The pyproject_hooks developers",
		website = "https://github.com/pypa/pyproject-hooks",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "packaging" },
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
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.pythonhosted.org/packages/source/p/pyproject_hooks/pyproject_hooks-$VER.tar.gz" \
			-o "pyproject_hooks-$VER.tar.gz"
		echo "$SHA512  pyproject_hooks-$VER.tar.gz" | sha512sum -c -
		tar -xf "pyproject_hooks-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "pyproject_hooks-$VER"
		python -m build --wheel --no-isolation
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "pyproject_hooks-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("pyproject_hooks-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/pyproject_hooks-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end
