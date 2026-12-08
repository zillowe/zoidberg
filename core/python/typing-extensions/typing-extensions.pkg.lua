local version = ZOI.VERSION or "4.16.0"
local sha512 = "a46564258597913027f8104ab84dc15cb09434f978e3cac423d2e7c916b400d24627351cd0cc7095e21b01246a6c7b0bcfc062e7c9c5e56e9b71fb4d659560bd"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "typing-extensions",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Backported and Experimental Type Hints for Python 3.9+",
	website = "https://github.com/python/typing_extensions",
	license = "PSF-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The typing_extensions developers",
		website = "https://github.com/python/typing_extensions",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "typing" },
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
			"https://files.pythonhosted.org/packages/source/t/typing_extensions/typing_extensions-$VER.tar.gz" \
			-o "typing_extensions-$VER.tar.gz"
		echo "$SHA512  typing_extensions-$VER.tar.gz" | sha512sum -c -
		tar -xf "typing_extensions-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "typing_extensions-$VER"
		python -m build --wheel --no-isolation --skip-dependency-check
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "typing_extensions-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("typing_extensions-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/typing_extensions-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end
