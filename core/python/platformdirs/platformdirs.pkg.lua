local version = ZOI.VERSION or "4.14.9"
local sha512 = "a421c815db36516af7cdf36bfadd46e3cffab25d81b6473bf0363fdc2360f08221d82848fb217dc4c4402eabe8ff4401a2ecbd5fdb736519d65205663d5691c2"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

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
					"zoi:@core/python/hatchling",
					"zoi:@core/python/hatch-vcs",
					"zoi:@core/python/hatch-fancy-pypi-readme",
					"zoi:@core/python/python-sbom",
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
			"https://files.pythonhosted.org/packages/source/p/platformdirs/platformdirs-$VER.tar.gz" \
			-o "platformdirs-$VER.tar.gz"
		echo "$SHA512  platformdirs-$VER.tar.gz" | sha512sum -c -
		tar -xf "platformdirs-$VER.tar.gz"
	]],
		opts
	)
end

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
