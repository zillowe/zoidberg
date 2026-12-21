local version = ZOI.VERSION or "1.2.4"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked against its
-- signature.
local sha512 =
	"8f9396a3242a7940c626caaf7b4aa84a819e005d11d612ca979179e2f5ff19f745c053a1510fc2205b60df6c5fb371153f1e353ea75df29da66279e134874174"
-- Alan Coopersmith, who signs X.Org releases (listed by Arch Linux).
local signing_keys = {
	"3AB285232C46AE43D8E192F4DAB0F78EA6E7E2D2",
}

-- As Arch Linux's xorg-mkfontscale: mkfontscale and mkfontdir, which index the
-- scalable and bitmap fonts of a directory (fonts.scale, fonts.dir) and the
-- encodings of @core/xorg/fonts-encodings (encodings.dir). Not included:
-- Arch's pacman hook that re-indexes /usr/share/fonts/* after font packages
-- change.

metadata({
	name = "mkfontscale",
	repo = "core/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Create an index of scalable and bitmap font files for X",
	website = "https://gitlab.freedesktop.org/xorg/app/mkfontscale",
	git = "https://gitlab.freedesktop.org/xorg/app/mkfontscale",
	license = "MIT-open-group AND X11 AND MIT AND HPND-sell-variant",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The X.Org Foundation",
		website = "https://www.x.org/",
	},
	bins = { "mkfontscale", "mkfontdir" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "mkfontscale", "mkfontdir" },
		hints = { dnf = "mkfontscale", pacman = "xorg-mkfontscale" },
	},
	tags = { "c", "x11", "xorg", "font" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/archive/individual/app/mkfontscale-" .. version .. ".tar.xz",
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
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libfontenc:dev",
					"zoi:@core/xorg/util-macros",
					"zoi:@core/xorg/xorgproto",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			-- mkfontdir is a shell script.
			"zoi:@core/bash",
			"zoi:@core/freetype2",
			"zoi:@core/glibc",
			"zoi:@core/xorg/libfontenc",
			"zoi:@core/zlib",
		},
	},
})

local src = "mkfontscale-" .. version

function build()
	autotools.configure(src, {})
	autotools.make(src)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- mkfontdir (mkfontscale -b -s -l) indexes a directory with one BDF font.
	sh.run([[
		test -x "$ROOT/usr/bin/mkfontscale"
		ls "$ROOT"/usr/share/man/man1/mkfontscale.1* >/dev/null
		w="$(mktemp -d "$PWD/mkfontscale-test.XXXXXX")"
		cat > "$w/t.bdf" <<'BDF'
STARTFONT 2.1
FONT -misc-test-medium-r-normal--8-80-75-75-c-80-iso8859-1
SIZE 8 75 75
FONTBOUNDINGBOX 8 8 0 0
STARTPROPERTIES 2
CHARSET_REGISTRY "ISO8859"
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
		PATH="$ROOT/usr/bin:$PATH" sh "$ROOT/usr/bin/mkfontdir" "$w"
		test "$(head -1 "$w/fonts.dir")" = 1
		grep -q '^t.bdf -misc-test-medium-r-normal--8-80-75-75-c-80-iso8859-1$' "$w/fonts.dir"
		rm -rf "$w"
	]])
	return true
end
