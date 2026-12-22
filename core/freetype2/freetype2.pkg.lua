local version = ZOI.VERSION or "2.15.0"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest, whose BLAKE2B matches Arch Linux's
-- PKGBUILD.
local sha512 =
	"5c29e8ee1e5c83b10c51251fa171899ee6e65ff7638e58d774eae05e348c42df8363a7bb9de1894f96a66975bde361310edf418a33423aabba377d0a37a48b8e"
-- Release signing key (Werner Lemberg), FreeType's maintainer; listed as a
-- valid key by Arch Linux.
local signing_key = "E30674707856409FF1948010BE6C3AAC63AD8E3F"

-- As Arch Linux builds the library, with its three patches (patches/) and
-- profile.d snippet (files/), PNG glyphs (colour emoji fonts) through
-- libpng and HarfBuzz loaded at run time (-Dharfbuzz=dynamic, as Arch
-- does: harfbuzz links FreeType, so linking it back would be a build
-- cycle; the autohinter uses it for OpenType-aware hinting of complex
-- scripts when core/harfbuzz is installed). Not built: Arch's ft2demos
-- (X11/Qt programs). Upstream's tests download their fonts and are not
-- run (Arch runs ft2demos' instead).

metadata({
	name = "freetype2",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Font rasterization library",
	website = "https://www.freetype.org/",
	git = "https://gitlab.freedesktop.org/freetype/freetype",
	license = "FTL OR GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The FreeType Project",
		website = "https://www.freetype.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libfreetype.so.6" },
		hints = { dnf = "freetype", pacman = "freetype2" },
	},
	provides = { "libfreetype.so" },
	backup = { "${usrroot}/etc/profile.d/freetype2.sh" },
	tags = { "c", "library", "font" },
	sources = {
		{
			url = {
				"https://download-mirror.savannah.gnu.org/releases/freetype/freetype-" .. version .. ".tar.xz",
				"https://download.savannah.gnu.org/releases/freetype/freetype-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/brotli:dev",
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/libpng",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			-- its .pc file requires brotli's
			"zoi:@core/brotli:dev",
			"zoi:@core/brotli:libs",
			"zoi:@core/bzip2",
			"zoi:@core/glibc",
			"zoi:@core/libpng",
			"zoi:@core/zlib",
		},
		optional = {
			"zoi:@core/harfbuzz: OpenType-aware autohinting of complex scripts",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local src = "freetype-" .. version

function prepare()
	-- Arch Linux's patches: the table validation modules, subpixel
	-- rendering, and long PCF family names.
	sh.run(
		[[
		cd "$SRC"
		for p in "$PKGLUADIR"/patches/*.patch; do
			patch -Np1 -i "$p"
		done
	]],
		{ SRC = src }
	)
end

function build()
	meson.setup(src, "build", {
		"-Ddefault_library=shared",
		"-Derror_strings=true",
		"-Dbrotli=enabled",
		"-Dbzip2=enabled",
		"-Dzlib=system",
		"-Dharfbuzz=dynamic",
		"-Dpng=enabled",
		"-Dhvf=disabled",
		"-Dtests=disabled",
	})
	meson.compile("build")
end

function package()
	meson.install("build")
	sh.run([[install -Dm644 "$PKGLUADIR/files/freetype2.sh" "$ROOT/etc/profile.d/freetype2.sh"]])
	zlicense(src .. "/LICENSE.TXT")
	zlicense(src .. "/docs/FTL.TXT")
	zlicense(src .. "/docs/GPLv2.TXT")
end

function test()
	-- A program built against the staged headers and library initialises
	-- FreeType, reports its version, and gets a readable error for a font
	-- file that is not one (error strings are built in).
	sh.run(
		[[
		test -f "$ROOT/usr/lib/pkgconfig/freetype2.pc"
		# PNG support is linked; HarfBuzz is dlopen()ed, not linked.
		readelf -d "$ROOT"/usr/lib/libfreetype.so.6 | grep -q 'NEEDED.*libpng16'
		if readelf -d "$ROOT"/usr/lib/libfreetype.so.6 | grep -q 'NEEDED.*libharfbuzz'; then
			exit 1
		fi
		grep -q '^#define FT_CONFIG_OPTION_USE_HARFBUZZ_DYNAMIC' \
			"$ROOT/usr/include/freetype2/freetype/config/ftoption.h"
		w="$(mktemp -d "$PWD/freetype-test.XXXXXX")"
		cd "$w"
		printf 'not a font' > bad.ttf
		cat > t.c <<'C'
#include <stdio.h>
#include <ft2build.h>
#include FT_FREETYPE_H
int main(void)
{
	FT_Library lib;
	FT_Face face;
	FT_Int a, b, c;
	if (FT_Init_FreeType(&lib))
		return 1;
	FT_Library_Version(lib, &a, &b, &c);
	printf("%d.%d.%d\n", a, b, c);
	FT_Error e = FT_New_Face(lib, "bad.ttf", 0, &face);
	const char *msg = FT_Error_String(e);
	printf("%s\n", msg ? msg : "no message");
	FT_Done_FreeType(lib);
	return e ? 0 : 2;
}
C
		gcc -I"$ROOT/usr/include/freetype2" t.c -o t -L"$ROOT/usr/lib" -lfreetype
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t > out
		head -1 out | grep -qx "$VER"
		sed -n 2p out | grep -qi 'unknown file format'
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
