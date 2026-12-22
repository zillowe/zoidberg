local version = ZOI.VERSION or "1.4.2"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked against its
-- signature.
local sha512 =
	"3def5f08bcb30ec3e0008f648478ebe1f65127d03e821613de550e95247812751b4ff31383739ad120123b2f69c87d819c18d44d1edee2ca51075a3c031e3a6f"
-- Alan Coopersmith, who signs X.Org releases (listed by Arch Linux).
local signing_keys = {
	"3AB285232C46AE43D8E192F4DAB0F78EA6E7E2D2",
}

-- As Arch Linux's xorg-font-util: the BDF font tools (bdftruncate, ucs2any),
-- the Unicode map files and the fontutil.m4 macros that X.Org's font modules
-- build with, rooted at /usr/share/fonts.

metadata({
	name = "font-util",
	repo = "core/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "X.Org font utilities",
	website = "https://gitlab.freedesktop.org/xorg/font/util",
	git = "https://gitlab.freedesktop.org/xorg/font/util",
	license = "MIT AND BSD-2-Clause AND MIT-open-group AND Unicode-3.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The X.Org Foundation",
		website = "https://www.x.org/",
	},
	bins = { "bdftruncate", "ucs2any" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "x11", "xorg", "font", "build" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/font/font-util-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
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
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/util-macros",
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

local src = "font-util-" .. version

function build()
	autotools.configure(src, {
		"--mandir=/usr/share/man",
		"--with-mapdir=/usr/share/fonts/util",
		"--with-fontrootdir=/usr/share/fonts",
	})
	autotools.make(src)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- ucs2any re-encodes a one-glyph BDF font through the staged ISO 8859-1
	-- map.
	sh.run(
		[[
		test -f "$ROOT/usr/share/fonts/util/map-ISO8859-1"
		test -f "$ROOT/usr/share/aclocal/fontutil.m4"
		test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion fontutil)" = "$VER"
		test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --variable=mapdir fontutil)" = /usr/share/fonts/util
		w="$(mktemp -d "$PWD/font-util-test.XXXXXX")"
		cd "$w"
		cat > t.bdf <<'BDF'
STARTFONT 2.1
FONT -misc-test-medium-r-normal--8-80-75-75-c-80-iso10646-1
SIZE 8 75 75
FONTBOUNDINGBOX 8 8 0 0
STARTPROPERTIES 2
CHARSET_REGISTRY "ISO10646"
CHARSET_ENCODING "1"
ENDPROPERTIES
CHARS 1
STARTCHAR A
ENCODING 65
SWIDTH 500 0
DWIDTH 8 0
BBX 8 8 0 0
BITMAP
18
24
42
7E
42
42
42
00
ENDCHAR
ENDFONT
BDF
		"$ROOT/usr/bin/ucs2any" t.bdf "$ROOT/usr/share/fonts/util/map-ISO8859-1" ISO8859-1
		grep -q '^ENCODING 65$' t-ISO8859-1.bdf
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
