local version = ZOI.VERSION or "9.65"
local sha512 =
	"4ffc8902b90cee10d68af8ddb9f3b9454d523ecd49cdaaed254b4d7a999462a8ad5ec1bb5d7684b09fefa41b5941ab533b167dad290003b51c795a633ca88913"
-- Upstream publishes no signature; the release tarball, as Arch Linux uses
-- it, is pinned by hash. The hash matches Arch Linux's PKGBUILD, Gentoo's
-- Manifest and Fedora's sources (sha512).

metadata({
	name = "hdparm",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A shell utility for manipulating Linux IDE drive/driver parameters",
	website = "https://sourceforge.net/projects/hdparm/",
	-- hdparm's own permissive terms (LICENSE.TXT, which Arch Linux names
	-- LicenseRef-BSD) and, as Arch Linux lists, GPL-3.0-or-later.
	license = "LicenseRef-hdparm AND GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mark Lord",
		website = "https://sourceforge.net/projects/hdparm/",
	},
	bins = { "hdparm", "idectl", "ultrabayd", "wiper.sh" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "hdparm" },
		hints = { dnf = "hdparm", pacman = "hdparm" },
	},
	tags = { "c", "cli", "storage" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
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
			"https://downloads.sourceforge.net/sourceforge/hdparm/hdparm-$VER.tar.gz" \
			-o "hdparm-$VER.tar.gz"
		echo "$SHA512  hdparm-$VER.tar.gz" | sha512sum -c -
		tar -xf "hdparm-$VER.tar.gz"

		# Arch Linux's patch: the Makefile passes LDFLAGS (full RELRO).
		cd "hdparm-$VER"
		patch -Np1 -i "$PKGLUADIR/patches/pass-ldflags.patch"
		# The patch also adds -s, which strips hdparm at link time; without
		# it the debug information goes to the debug sub-package instead.
		sed -i 's/^LDFLAGS := -s /LDFLAGS := /' Makefile
	]],
		opts
	)
end

function build()
	cmd([[make -C "hdparm-$VER"]], opts)
end

function package()
	cmd(
		[[
		cd "hdparm-$VER"
		mkdir -p "$ROOT/usr/bin"
		make DESTDIR="$ROOT" sbindir=/usr/bin install
		install -m755 contrib/idectl "$ROOT/usr/bin"
		install -m755 contrib/ultrabayd "$ROOT/usr/bin"

		install -Dm644 wiper/README.txt "$ROOT/usr/share/doc/wiper/README.txt"
		install -Dm755 wiper/wiper.sh "$ROOT/usr/bin/wiper.sh"
	]],
		opts
	)

	zlicense("hdparm-" .. version .. "/LICENSE.TXT")
end

function test()
	cmd([["$ROOT/usr/bin/hdparm" -V]], opts)
	return true
end
