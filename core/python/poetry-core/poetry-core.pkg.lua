local version = ZOI.VERSION or "2.5.0"
local sha512 = "a6e2b6369ef674566d43df66a23c1ce6b9c9d20ed291742845bf95e8049ca395fccc373ef25871867ebb9ae3ec54d3a33f99e49c1c2c123ce6743653c8a27b09"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "poetry-core",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Poetry PEP 517 Build Backend",
	website = "https://github.com/python-poetry/poetry-core",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The poetry-core developers",
		website = "https://github.com/python-poetry/poetry-core",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "build-tool", "packaging" },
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
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/fastjsonschema",
			"zoi:@core/python/lark",
			"zoi:@core/python/packaging",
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
			"https://files.pythonhosted.org/packages/source/p/poetry-core/poetry_core-$VER.tar.gz" \
			-o "poetry_core-$VER.tar.gz"
		echo "$SHA512  poetry_core-$VER.tar.gz" | sha512sum -c -
		tar -xf "poetry_core-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "poetry_core-$VER"
		python -m build --wheel --no-isolation
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "poetry_core-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("poetry_core-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/poetry_core-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end
