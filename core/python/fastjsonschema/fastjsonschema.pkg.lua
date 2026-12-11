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
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/f/fastjsonschema/fastjsonschema-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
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
local opts = { check = true, env = { VER = version } }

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
