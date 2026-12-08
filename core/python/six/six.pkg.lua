local version = ZOI.VERSION or "1.17.0"
local sha512 = "fcfa58b03877ac3ac00a4f85b5fea4fecb2a010244451aa95013637a0aa21529f3dcfe25c0a07c72da46da1fa12bc0c16b6c641c40c6ab2133e5b5cbb5a71e4b"
-- PyPI sdists are not PGP-signed. The hash matches Gentoo's Manifest.
-- (Arch Linux builds the unsigned git tag; the sdist is the same release.)

metadata({
	name = "six",
	repo = "core/python",
	version = version,
	revision = "2",
	-- Moved from @core/python-six.
	replaces = { "@core/python-six<=1.17.0" },
	description = "Python 2 and 3 compatibility utilities",
	website = "https://github.com/benjaminp/six",
	git = "https://github.com/benjaminp/six",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Benjamin Peterson",
		website = "https://github.com/benjaminp/six",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "compatibility" },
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
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@core/tar",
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
		fetch() {
			for base in \
				"https://files.pythonhosted.org/packages/source/s/six"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "six-$VER.tar.gz"
		echo "$SHA512  six-$VER.tar.gz" | sha512sum -c -
		tar -xf "six-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "six-$VER"
		python -m build --wheel --no-isolation
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "six-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("six-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python -c "import six; print(six.__version__)"
	]],
		opts
	)
	return true
end
