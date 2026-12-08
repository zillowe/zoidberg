local version = ZOI.VERSION or "2.2.2"
local sha512 = "7e78b3bb7eb62be8a308fe4406b0c72170f9a057010b02a1f8f0d2b33b5d19682d8795bb573728ebe941957ec60d86edd9db57659f63a4a2d788c7176907f067"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "autocommand",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "A library to create a command-line program from a function",
	website = "https://github.com/Lucretiel/autocommand",
	license = "LGPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The autocommand developers",
		website = "https://github.com/Lucretiel/autocommand",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "cli-parser" },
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
			"https://files.pythonhosted.org/packages/source/a/autocommand/autocommand-$VER.tar.gz" \
			-o "autocommand-$VER.tar.gz"
		echo "$SHA512  autocommand-$VER.tar.gz" | sha512sum -c -
		tar -xf "autocommand-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "autocommand-$VER"
		python -m build --wheel --no-isolation
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "autocommand-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("autocommand-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/autocommand-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end
