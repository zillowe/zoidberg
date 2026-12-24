local version = ZOI.VERSION or "9.65"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"4ffc8902b90cee10d68af8ddb9f3b9454d523ecd49cdaaed254b4d7a999462a8ad5ec1bb5d7684b09fefa41b5941ab533b167dad290003b51c795a633ca88913"
-- Upstream publishes no signature; the release tarball, as Arch Linux uses
-- it, is pinned by hash. The hash matches Arch Linux's PKGBUILD, Gentoo's
-- Manifest and Fedora's sources (sha512).

-- As Arch Linux builds it. Upstream has no tests (Arch runs none). Rocky
-- Linux's patches are static-analysis cleanups (resource leaks, dead code);
-- not taken.

metadata({
	name = "hdparm",
	repo = "core",
	version = version,
	revision = "2",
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
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/sourceforge/hdparm/hdparm-" .. version .. ".tar.gz",
				"https://distfiles.gentoo.org/distfiles/66/hdparm-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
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

local src = "hdparm-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			# Arch Linux's patch: the Makefile passes LDFLAGS (full RELRO).
			patch -Np1 -i "$PKGLUADIR/patches/pass-ldflags.patch"
			# The patch also adds -s, which strips hdparm at link time;
			# without it Zoi strips it and keeps the debug information for
			# the debug sub-package.
			sed -i 's/^LDFLAGS := -s /LDFLAGS := /' Makefile
		]],
			{ SRC = src }
		)
	end)
end

function build()
	sh.run([[make -C "$SRC" -j"$(nproc)"]], { SRC = src })
end

function package()
	sh.run(
		[[
		cd "$SRC"
		mkdir -p "$ROOT/usr/bin"
		make DESTDIR="$ROOT" sbindir=/usr/bin install
		install -m755 contrib/idectl contrib/ultrabayd "$ROOT/usr/bin"
		install -Dm644 wiper/README.txt "$ROOT/usr/share/doc/wiper/README.txt"
		install -Dm755 wiper/wiper.sh "$ROOT/usr/bin/wiper.sh"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE.TXT")
end

function test()
	-- hdparm needs a real disk; here, the staged program runs, is built
	-- with full RELRO (Arch's patch), and the scripts parse.
	sh.run(
		[[
		"$ROOT/usr/bin/hdparm" -V | grep -qF "v$VER"
		readelf -d "$ROOT/usr/bin/hdparm" | grep -q 'BIND_NOW'
		readelf -l "$ROOT/usr/bin/hdparm" | grep -q 'GNU_RELRO'
		bash -n "$ROOT/usr/bin/wiper.sh"
		sh -n "$ROOT/usr/bin/idectl"
		sh -n "$ROOT/usr/bin/ultrabayd"
	]],
		{ VER = version }
	)
	return true
end
