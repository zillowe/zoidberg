local version = ZOI.VERSION or "2.21.2"
local sha512 = "9e16f533065267ba48eeda70e8a41fdc10b1b99832a3ddaa0d48d01a783e4555d2fb790201ca3f47b959d3e1f06f68b9f83672f90cc1969355d28f0f24cb9837"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "fastjsonschema",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Fastest Python implementation of JSON schema",
	website = "https://github.com/horejsek/python-fastjsonschema",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The fastjsonschema developers",
		website = "https://github.com/horejsek/python-fastjsonschema",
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
			"https://files.pythonhosted.org/packages/source/f/fastjsonschema/fastjsonschema-$VER.tar.gz" \
			-o "fastjsonschema-$VER.tar.gz"
		echo "$SHA512  fastjsonschema-$VER.tar.gz" | sha512sum -c -
		tar -xf "fastjsonschema-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "fastjsonschema-$VER"
		python -m build --wheel --no-isolation
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "fastjsonschema-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("fastjsonschema-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/fastjsonschema-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end
