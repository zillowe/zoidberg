local version = ZOI.VERSION or "1.18.6"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512). Arch Linux builds the git tag (unsigned).
local sha512 =
	"a38bc075ef562a8cc027a3389490f970ed0af3d1c914cfafc91203f7fc8c9d2f6b44b0976d861655f346a2dc51d95a2abceb88e02d0e4999ecb19febf87c4ea6"

-- As Arch Linux builds it: the image, PNG, FreeType and fontconfig, Xlib,
-- XCB and XRender, PDF, PostScript, SVG and script backends, the GObject
-- library, cairo-trace, and the API reference (gtk-doc). Off, as in Arch
-- Linux: DirectWrite, libspectre (the PostScript test comparisons), the
-- symbol lookup of cairo-trace (binutils' libbfd) and upstream's tests
-- (which need the comparison backends and fonts; Arch Linux does not run
-- them either).
-- Split into main (the libraries and cairo-trace), dev (headers, .so
-- links, pkg-config files) and docs (Arch's cairo-docs).

metadata({
	name = "cairo",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "2D graphics library with support for multiple output devices",
	website = "https://cairographics.org/",
	git = "https://gitlab.freedesktop.org/cairo/cairo",
	license = "LGPL-2.1-only OR MPL-1.1",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Carl Worth, Keith Packard and the cairo contributors",
		website = "https://cairographics.org/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "cairo-trace" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libcairo.so", "libcairo-gobject.so", "libcairo-script-interpreter.so" },
		dev = {},
		docs = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libcairo.so.2", "libcairo-gobject.so.2" },
			hints = { dnf = "cairo", pacman = "cairo", apt = "libcairo2" },
		},
	},
	tags = { "c", "library", "graphics", "2d", "vector" },
	sources = {
		{
			url = "https://cairographics.org/releases/cairo-" .. version .. ".tar.xz",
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
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					-- The API reference.
					"zoi:@core/gtk-doc",
					"zoi:@core/libpng",
					"zoi:@core/lzo",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pixman:dev",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxrender:dev",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					-- cairo-trace is a shell script.
					"zoi:@core/bash",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libpng",
					"zoi:@core/lzo",
					"zoi:@core/pixman",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxcb",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xorg/libxrender",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libpng",
					"zoi:@core/pixman:dev",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxrender:dev",
					"zoi:@main/cairo",
				},
			},
			docs = {},
		},
	},
})

local src = "cairo-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libcairo.so",
	"usr/lib/libcairo-gobject.so",
	"usr/lib/libcairo-script-interpreter.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Ddwrite=disabled",
			"-Dgtk_doc=true",
			"-Dspectre=disabled",
			"-Dsymbol-lookup=disabled",
			"-Dtests=disabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/share/gtk-doc" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/gtk-doc" })
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING-LGPL-2.1")
	zlicense(src .. "/COPYING-MPL-1.1")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests are off (as Arch Linux): a small program draws
		-- text and shapes with the just-built library and writes a PNG, a
		-- PDF and an SVG.
		main = [[
			test -e "$ROOT/usr/lib/libcairo.so.2"
			test -e "$ROOT/usr/lib/libcairo-gobject.so.2"
			test -e "$ROOT/usr/lib/libcairo-script-interpreter.so.2"
			for lib in libpixman libpng libfreetype libfontconfig libxcb libX11 libXrender; do
				readelf -d "$ROOT/usr/lib/libcairo.so.2" | grep -q "$lib"
			done
			cat > cairo-test.c <<'EOF'
#include <cairo.h>
#include <cairo-pdf.h>
#include <cairo-svg.h>
static void draw(cairo_t *cr) {
	cairo_set_source_rgb(cr, 1, 0.5, 0);
	cairo_rectangle(cr, 10, 10, 80, 40);
	cairo_fill(cr);
	cairo_move_to(cr, 10, 80);
	cairo_select_font_face(cr, "sans-serif", CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_BOLD);
	cairo_set_font_size(cr, 16);
	cairo_show_text(cr, "Zoi");
}
int main(void) {
	cairo_surface_t *s = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, 100, 100);
	cairo_t *cr = cairo_create(s);
	draw(cr);
	if (cairo_surface_write_to_png(s, "cairo-test.png") != CAIRO_STATUS_SUCCESS) return 1;
	cairo_destroy(cr);
	cairo_surface_destroy(s);
	s = cairo_pdf_surface_create("cairo-test.pdf", 100, 100);
	cr = cairo_create(s);
	draw(cr);
	cairo_destroy(cr);
	cairo_surface_destroy(s);
	s = cairo_svg_surface_create("cairo-test.svg", 100, 100);
	cr = cairo_create(s);
	draw(cr);
	cairo_destroy(cr);
	cairo_surface_destroy(s);
	return 0;
}
EOF
			cc -o cairo-test cairo-test.c -I"$SRC/src" -Ibuild/src -Lbuild/src -lcairo
			LD_LIBRARY_PATH="$PWD/build/src" ./cairo-test
			head -c 8 cairo-test.png | grep -q 'PNG'
			head -c 5 cairo-test.pdf | grep -q '%PDF'
			grep -q '<svg' cairo-test.svg
		]],
		dev = [[
			test -f "$ROOT/usr/include/cairo/cairo.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion cairo)" = "$VER"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" \
				cairo-xcb cairo-xlib cairo-ft cairo-png cairo-gobject cairo-pdf cairo-svg
		]],
		docs = [[test -s "$ROOT/usr/share/gtk-doc/html/cairo/index.html"]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
