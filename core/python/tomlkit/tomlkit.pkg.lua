local version = ZOI.VERSION or "0.15.3"
local sha512 = "11d2733cb451927d11d1ae4b62628f234999b0fee73576a4650805e6aebe2aef78ccd83e972584966bd93db7325d4de148ecae77cbdfd550281998f3656aafcb"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "tomlkit",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Style preserving TOML library",
	website = "https://github.com/python-poetry/tomlkit",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The tomlkit developers",
		website = "https://github.com/python-poetry/tomlkit",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "toml", "parser" },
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
					"zoi:@core/python/poetry-core",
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
			"https://files.pythonhosted.org/packages/source/t/tomlkit/tomlkit-$VER.tar.gz" \
			-o "tomlkit-$VER.tar.gz"
		echo "$SHA512  tomlkit-$VER.tar.gz" | sha512sum -c -
		tar -xf "tomlkit-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "tomlkit-$VER"
		python -m build --wheel --no-isolation
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "tomlkit-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("tomlkit-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/tomlkit-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end
