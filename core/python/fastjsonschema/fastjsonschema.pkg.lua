local version = ZOI.VERSION or "2.22.3"
local sha512 = "2af8e4778450807b00844161c6cb2ca3b045c64e5c3b41bff13f9e65ee8729ec73039dda70734b0c2352168ee6551b043e154953e8418ea642e2b5af8d0d8132"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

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
	tags = { "python", "library", "json", "validation" },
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
