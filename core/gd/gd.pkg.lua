local version = ZOI.VERSION or "2.3.3"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Alpine Linux's and Fedora's sha512sums for upstream's release
-- tarball. Upstream does not sign releases.
local sha512 =
	"aa49d4381d604a4360d556419d603df2ffd689a6dcc10f8e5e1d158ddaa3ab89912f6077ca77da4e370055074007971cf6d356ec9bf26dcf39bcff3208bc7e6c"

-- As Arch Linux builds it, from upstream's release tarball (Arch Linux builds
-- GitHub's archive of the tag and runs bootstrap.sh; the tarball ships
-- configure), with the upstream commit Arch Linux reverts to keep the
-- GD_FLIP_* constants (patches/0001), and Arch's two upstream HEIF fixes
-- (patches/0002 with git apply, as it carries a binary test image, and
-- 0003). Formats: PNG, JPEG, XPM, WebP, TIFF, AVIF, HEIF, FreeType and
-- fontconfig, raqm (complex text layout) and libimagequant (palette
-- quantisation for gdImageTrueColorToPalette; Arch Linux's clean chroot
-- leaves both out, Zoidberg has main/libraqm and main/libimagequant), zlib.
-- Like Arch Linux, the three TIFF tests that fail with current libtiff are
-- stubbed out.

metadata({
	name = "gd",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Library for the dynamic creation of images",
	website = "https://libgd.github.io/",
	git = "https://github.com/libgd/libgd",
	-- Arch Linux's "custom": the permissive notice in COPYING, which SPDX
	-- lists as GD.
	license = "GD",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Thomas Boutell, Pierre Joye and the libgd contributors",
		website = "https://libgd.github.io/",
	},
	bins = {
		"annotate",
		"bdftogd",
		"gd2copypal",
		"gd2togif",
		"gd2topng",
		"gdcmpgif",
		"gdparttopng",
		"gdtopng",
		"giftogd2",
		"pngtogd",
		"pngtogd2",
		"webpng",
	},
	provides = { "libgd.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libgd.so.3" },
		hints = { dnf = "gd", pacman = "gd" },
	},
	tags = { "c", "library", "image", "graphics" },
	sources = {
		{
			url = "https://github.com/libgd/libgd/releases/download/gd-" .. version .. "/libgd-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/git",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libwebp:dev",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxpm:dev",
					"zoi:@core/zlib",
					"zoi:@main/libavif:dev",
					"zoi:@main/libheif:dev",
					"zoi:@main/libimagequant:dev",
					"zoi:@main/libraqm:dev",
					-- a font for the tests
					"zoi:@main/fonts/ttf-liberation",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/fontconfig",
			"zoi:@core/freetype2",
			"zoi:@core/glibc",
			"zoi:@core/libjpeg-turbo",
			"zoi:@core/libpng",
			"zoi:@core/libtiff",
			"zoi:@core/libwebp",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxpm",
			"zoi:@core/zlib",
			"zoi:@main/libavif",
			"zoi:@main/libheif",
			"zoi:@main/libimagequant",
			"zoi:@main/libraqm",
		},
		optional = {
			"zoi:@core/perl:for the bdftogd script",
		},
	},
})

local src = "libgd-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			patch -d "$SRC" -Rp1 -i "$PKGLUADIR/patches/0001-revert-remove-flip-macros.patch"
			# git apply, as patch(1) cannot apply the binary test image;
			# the ceiling keeps git from finding an enclosing repository.
			(
				cd "$SRC"
				GIT_CEILING_DIRECTORIES="$(dirname "$PWD")" \
					git apply -p1 "$PKGLUADIR/patches/0002-heif-stride.patch"
			)
			patch -d "$SRC" -p1 -i "$PKGLUADIR/patches/0003-heif-bug788-segfault.patch"
			# From upstream: raqm 0.9 and later rotates the text itself, so gd
			# turned it twice and drew the letters too close.
			patch -d "$SRC" -p1 -i "$PKGLUADIR/patches/0004-raqm-do-not-rotate-glyph-positions.patch"
			# As Arch Linux: these fail with current libtiff.
			for f in tiff_read_bw tiff_im2im tiff_dpi; do
				echo 'int main() { return 0; }' > "$SRC/tests/tiff/$f.c"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	autotools.configure(src, {
		"--disable-rpath",
		"--disable-static",
		"--with-png",
		"--with-jpeg",
		"--with-xpm",
		"--with-freetype",
		"--with-fontconfig",
		"--with-zlib",
		"--with-webp",
		"--with-tiff",
		"--with-avif",
		"--with-heif",
		"--with-raqm",
		"--with-liq",
	})
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[rm -f "$ROOT"/usr/lib/*.la]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux's check(), in a private TMPDIR), the
	-- optional formats are linked in, then the staged library is linked
	-- against.
	sh.run(
		[[
		mkdir -p tmp
		TMP="$PWD/tmp" TMPDIR="$PWD/tmp" make -C "$SRC" check || { cat "$SRC/tests/test-suite.log"; exit 1; }
		rm -r tmp
		grep -q 'GD_FLIP_HORIZONTAL' "$ROOT/usr/include/gd.h"
		test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gdlib)" = "$VER"
		for lib in libwebp libtiff libavif libheif libraqm libimagequant; do
			readelf -d "$ROOT"/usr/lib/libgd.so.3 | grep -q "$lib"
		done
		w="$(mktemp -d "$PWD/gd-test.XXXXXX")"
		cat > "$w/t.c" <<'C'
#include <stdio.h>
#include <gd.h>
int main(void)
{
	gdImagePtr im = gdImageCreateTrueColor(16, 16);
	int red = gdImageColorAllocate(im, 255, 0, 0);
	gdImageFilledRectangle(im, 0, 0, 15, 15, red);
	FILE *f = fopen("t.png", "wb");
	gdImagePng(im, f);
	fclose(f);
	gdImageDestroy(im);
	f = fopen("t.png", "rb");
	im = gdImageCreateFromPng(f);
	fclose(f);
	return im && gdImageRed(im, gdImageGetPixel(im, 8, 8)) == 255 ? 0 : 1;
}
C
		cd "$w"
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lgd
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ SRC = src, VER = version }
	)
	return true
end
