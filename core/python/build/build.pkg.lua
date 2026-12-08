local version = ZOI.VERSION or "1.6.1"
local sha512 = "6d1a0704a8888cc3ad5728b9c47803248e4d393eeabfde0b6a338b5cacf69ee927b618d696a8e7f491cc596771d63868b490782e2775867ef98e9bc452b36d05"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "build",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "A simple, correct Python build frontend",
	website = "https://github.com/pypa/build",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The build developers",
		website = "https://github.com/pypa/build",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "pyproject-build" },
		hints = { dnf = "python3-build", pacman = "python-build" },
	},
	tags = { "python", "cli", "build-tool", "packaging" },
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
			"zoi:@core/python/packaging",
			"zoi:@core/python/pyproject-hooks",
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
			"https://files.pythonhosted.org/packages/source/b/build/build-$VER.tar.gz" \
			-o "build-$VER.tar.gz"
		echo "$SHA512  build-$VER.tar.gz" | sha512sum -c -
		tar -xf "build-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "build-$VER"
		python -m build --wheel --no-isolation
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "build-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("build-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/build-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end
