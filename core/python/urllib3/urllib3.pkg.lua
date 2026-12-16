local version = ZOI.VERSION or "2.8.1"
local sha512 = "9c89af41d908f60023ca6c9fcf47e75e4f0e1dc7dec0a77d2c2bec89418c2af3bc3cbb94d171bb38c3f26480dd39bd1f6f91872464e624411c05bfaa213df1a6"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "urllib3",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "HTTP library with thread-safe connection pooling, file post, and more",
	website = "https://urllib3.readthedocs.io/",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The urllib3 developers",
		website = "https://urllib3.readthedocs.io/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "http", "networking" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/u/urllib3/urllib3-" .. version .. ".tar.gz",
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
					"zoi:@core/python/hatchling",
					"zoi:@core/python/hatch-vcs",
					"zoi:@core/python/setuptools-scm",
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
local opts = { check = true, env = { VER = version, TOP = "urllib3-" .. version } }

function build()
	cmd(
		[[
		cd "$TOP"
		python -m build --wheel --no-isolation --skip-dependency-check
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "$TOP"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("urllib3-" .. version .. "/LICENSE.txt")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/urllib3-"$VER".dist-info/METADATA
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c "import urllib3"
	]],
		opts
	)
	return true
end
