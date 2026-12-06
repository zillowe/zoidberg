local version = ZOI.VERSION or "1.32.4"
local sha512 = "17891af550c08ba7c4a35c8accab54201a2b938404e3ba1d853cd6d6e6760e3faedb76a2bf10d8de42bff70f975ad77f68b3bba71355ae3dfc9f28315265c5be"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "hatchling",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Modern, extensible Python build backend",
	website = "https://hatch.pypa.io/",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The hatchling developers",
		website = "https://hatch.pypa.io/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "hatchling" },
		hints = { dnf = "python3-hatchling", pacman = "python-hatchling" },
	},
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
					"zoi:@core/python/editables",
					"zoi:@core/python/packaging",
					"zoi:@core/python/pathspec",
					"zoi:@core/python/pluggy",
					"zoi:@core/python/trove-classifiers",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/editables",
			"zoi:@core/python/packaging",
			"zoi:@core/python/pathspec",
			"zoi:@core/python/pluggy",
			"zoi:@core/python/tomlkit",
			"zoi:@core/python/trove-classifiers",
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
			"https://files.pythonhosted.org/packages/source/h/hatchling/hatchling-$VER.tar.gz" \
			-o "hatchling-$VER.tar.gz"
		echo "$SHA512  hatchling-$VER.tar.gz" | sha512sum -c -
		tar -xf "hatchling-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "hatchling-$VER"
		python -m build --wheel --no-isolation --skip-dependency-check
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "hatchling-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("hatchling-" .. version .. "/LICENSE.txt")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/hatchling-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end
