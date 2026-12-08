local version = ZOI.VERSION or "11.2.1"
local sha512 = "765f8efebc11e985d261f55d9ecd45c8b318a2de0e6e584b291d15f36e1e423119d90cde27d45c0c0f0330b3904afc7f2453f66f5c8d605fd44e234406027db3"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "more-itertools",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "More routines for operating on iterables, beyond itertools",
	website = "https://github.com/more-itertools/more-itertools",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The more-itertools developers",
		website = "https://github.com/more-itertools/more-itertools",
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
			"https://files.pythonhosted.org/packages/source/m/more-itertools/more_itertools-$VER.tar.gz" \
			-o "more_itertools-$VER.tar.gz"
		echo "$SHA512  more_itertools-$VER.tar.gz" | sha512sum -c -
		tar -xf "more_itertools-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "more_itertools-$VER"
		python -m build --wheel --no-isolation
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "more_itertools-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("more_itertools-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/more_itertools-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end
