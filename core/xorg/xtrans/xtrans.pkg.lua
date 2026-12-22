local version = ZOI.VERSION or "1.6.0"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums.
local sha512 =
	"e0ac4a2df0eeacdf23cedd74fee063a8eea81d05c4c4c9a9a113b9b4238db7cacb3c831973ac647fe1a5b06426dcdf0b2f8be5ac27862700333269880e25725b"
-- Upstream signs the release with 4A193C06D35E7C670FA4EF0BA2FB9E081F2D130E
-- (Alan Coopersmith's earlier key, listed by Arch Linux), but it is a DSA-1024
-- key bound with SHA-1 self-signatures, which Zoi's verifier (Sequoia's
-- standard policy) rejects; the pinned hash is the trust anchor.

-- As Arch Linux: xtrans is source code (C files included by libX11, libICE
-- and the X servers) with its autoconf macro and pkg-config file; nothing is
-- compiled.

metadata({
	name = "xtrans",
	repo = "core/xorg",
	version = version,
	revision = "1",
	description = "X transport library (network transport code shared by X.Org modules)",
	website = "https://gitlab.freedesktop.org/xorg/lib/libxtrans",
	git = "https://gitlab.freedesktop.org/xorg/lib/libxtrans",
	license = "HPND AND HPND-sell-variant AND MIT AND MIT-open-group AND X11",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The X.Org Foundation",
		website = "https://www.x.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "headers", "x11", "xorg", "network" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/lib/xtrans-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/make",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
})

local src = "xtrans-" .. version

function build()
	autotools.configure(src, {})
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	sh.run(
		[[
		test -f "$ROOT/usr/include/X11/Xtrans/Xtrans.c"
		test -f "$ROOT/usr/include/X11/Xtrans/Xtrans.h"
		test -f "$ROOT/usr/share/aclocal/xtrans.m4"
		test "$(pkg-config --with-path="$ROOT/usr/share/pkgconfig" --modversion xtrans)" = "$VER"
	]],
		{ VER = version }
	)
	return true
end
