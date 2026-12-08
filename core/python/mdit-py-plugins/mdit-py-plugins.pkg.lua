local version = ZOI.VERSION or "0.7.0"
local sha512 = "34c395dfb553d3f44477de18694edcaccc74f5427218256f7b87278f3bb52eaf0d53a2a1bfee83b5325a768e7c216389c79c2305795c66c4310f4cfafca1ebe8"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "mdit-py-plugins",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Collection of plugins for markdown-it-py",
	website = "https://github.com/executablebooks/mdit-py-plugins",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The mdit-py-plugins developers",
		website = "https://github.com/executablebooks/mdit-py-plugins",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "markdown" },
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
			"zoi:@core/python/markdown-it-py",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "mdit_py_plugins-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.pythonhosted.org/packages/source/m/mdit-py-plugins/mdit_py_plugins-$VER.tar.gz" \
			-o "mdit_py_plugins-$VER.tar.gz"
		echo "$SHA512  mdit_py_plugins-$VER.tar.gz" | sha512sum -c -
		tar -xf "mdit_py_plugins-$VER.tar.gz"
	]],
		opts
	)
end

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
	zlicense("mdit_py_plugins-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/mdit_py_plugins-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end
