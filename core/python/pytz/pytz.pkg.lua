local version = ZOI.VERSION or "2026.1"
local sha512 = "2e8a8a55185cd54b286fed40034c8c7e0de6ba9f37828b225e107b8553a3f3863b9cb34001c9793ab194c2d34172689139e3137f31cec0b8d0be8deaa800d451"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Arch Linux's PKGBUILD.
-- Arch Linux's version: its system tzdata patch does not apply to newer
-- releases, whose bundled time zone data is not used here anyway.

metadata({
	name = "pytz",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "World timezone definitions, modern and historical",
	website = "https://pythonhosted.org/pytz",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The pytz developers",
		website = "https://pythonhosted.org/pytz",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"pacman:base-devel",
					"pacman:curl",
					"pacman:python",
					"pacman:python-build",
					"pacman:python-installer",
					"pacman:python-setuptools",
					"pacman:python-wheel",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/tzdata",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "pytz-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.pythonhosted.org/packages/source/p/pytz/pytz-$VER.tar.gz" \
			-o "pytz-$VER.tar.gz"
		echo "$SHA512  pytz-$VER.tar.gz" | sha512sum -c -
		tar -xf "pytz-$VER.tar.gz"
		patch -d "$TOP" -Np2 -i "$PKGLUADIR/patches/0001-use-the-system-zoneinfo.patch"
		# As Arch Linux: use the system time zone data (@core/tzdata).
		rm -r "$TOP/pytz/zoneinfo"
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
	zlicense("pytz-" .. version .. "/LICENSE.txt")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/pytz-"$VER".dist-info/METADATA
	]],
		opts
	)
	return true
end
