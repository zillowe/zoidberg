local version = ZOI.VERSION or "4.15.1"
local sha512 = "bb9f6c64b48a08221d7071016061b2ebce8f99cb10f4b332c3126a4dddd7d44fbaed623634aadf66e90d3c841e4a888f580920adce955b1223c5eadf09e5a485"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "platformdirs",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "A small Python package for determining appropriate platform-specific dirs, e.g. a `user data dir`",
	website = "https://github.com/tox-dev/platformdirs",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The platformdirs developers",
		website = "https://github.com/tox-dev/platformdirs",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "filesystem" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/platformdirs/platformdirs-" .. version .. ".tar.gz",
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
					"zoi:@core/python/hatch-fancy-pypi-readme",
					"zoi:@core/python/python-sbom",
					"zoi:@core/python/python-sbom-backend",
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
		cd "platformdirs-$VER"
		python -m build --wheel --no-isolation
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "platformdirs-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("platformdirs-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/platformdirs-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end
