local version = ZOI.VERSION or "0.10.0"
local sha512 = "d71fef5af1195df6b8b54c0c0f109cb465357b0ff625d438c071f2ea54461ecfe6c72d11420dfaf5c3bb3d4b502dec21489a73252fcf2956c7cae60639df5c7f"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "zipremove",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Extend `zipfile` with remove-related capabilities",
	website = "https://github.com/tox-dev/zipremove",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The zipremove developers",
		website = "https://github.com/tox-dev/zipremove",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "zip", "archive" },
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
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.pythonhosted.org/packages/source/z/zipremove/zipremove-$VER.tar.gz" \
			-o "zipremove-$VER.tar.gz"
		echo "$SHA512  zipremove-$VER.tar.gz" | sha512sum -c -
		tar -xf "zipremove-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "zipremove-$VER"
		python -m build --wheel --no-isolation
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "zipremove-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("zipremove-" .. version .. "/LICENSE.txt")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/zipremove-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end
