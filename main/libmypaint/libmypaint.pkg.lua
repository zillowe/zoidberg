local version = ZOI.VERSION or "1.6.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local sh = REQUIRE("sh")
-- Upstream's release tarball (configure generated), as Fedora downloads
-- it; the hash matches Fedora's sources file (SHA512). Arch Linux builds
-- GitHub's archive of the same tag (regenerating configure). Upstream
-- signs nothing.
local sha512 =
	"e9413fd6a5336791ab3228a5ad9e7f06871d075c7ded236942f896a205ba44ea901a945fdc97b8be357453a1505331b59e824fe67500fbcda0cc4f11f79af608"

-- libmypaint, MyPaint's brush engine library, as Arch Linux builds it:
-- json-c for brush files, the GObject wrappers and their introspection
-- data (MyPaint-1.6), OpenMP and translations, and libmypaint-gegl (GEGL
-- buffers as brush surfaces, with its MyPaintGegl-1.6 introspection data),
-- as Arch Linux's --enable-gegl; it is a sub-package here, so libmypaint
-- alone does not pull in GEGL (Krita, @main/kde/krita, paints MyPaint
-- brushes with libmypaint and does not use it). Left off: the Doxygen
-- reference (--enable-docs only generates it into the build tree; Arch
-- Linux's package installs none of it either). Upstream's tests (make
-- check, with the GEGL surface test) run in test(), as Arch Linux.
--   main: libmypaint, its typelib and translations
--   gegl: libmypaint-gegl and its typelib
--   dev:  the headers, .so links, pkg-config files and GIR XML

metadata({
	name = "libmypaint",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Library for making brushstrokes which is used by MyPaint and other projects",
	website = "https://github.com/mypaint/libmypaint",
	git = "https://github.com/mypaint/libmypaint",
	license = "ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The MyPaint Development Team",
		website = "http://mypaint.org/",
	},
	sub_packages = { "main", "gegl", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		gegl = {},
		dev = {},
	},
	sub_provides = {
		main = { "libmypaint.so" },
		gegl = { "libmypaint-gegl.so" },
		dev = {},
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
			libs = { "libmypaint.so.0" },
			hints = { dnf = "libmypaint", pacman = "libmypaint", apt = "libmypaint-1.5-1" },
		},
	},
	tags = { "c", "library", "painting", "graphics" },
	sources = {
		{
			url = "https://github.com/mypaint/libmypaint/releases/download/v"
				.. version
				.. "/libmypaint-"
				.. version
				.. ".tar.xz",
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
					"zoi:@core/gettext",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/intltool",
					"zoi:@core/json-c",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/babl:dev",
					"zoi:@main/gegl:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgomp",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/json-c",
				},
			},
			gegl = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/babl",
					"zoi:@main/gegl",
					"zoi:@main/libmypaint",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@core/json-c",
					"zoi:@main/libmypaint",
				},
				optional = {
					"zoi:@main/gegl:dev: building against libmypaint-gegl",
					"zoi:@main/libmypaint:gegl: building against libmypaint-gegl",
				},
			},
		},
	},
})

local src = "libmypaint-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libmypaint.so",
	"usr/lib/libmypaint-gegl.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}
local gegl_files = {
	"usr/lib/libmypaint-gegl.so.*",
	"usr/lib/girepository-1.0/MyPaintGegl-*.typelib",
}

function build()
	autotools.configure(src, { "--enable-gegl", "--disable-docs", "--disable-static" })
	autotools.as_needed(src)
	autotools.make(src)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove(gegl_files)
	elseif sub == "gegl" then
		files.keep(gegl_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			make -C "$SRC" -j"$(nproc)" check
			test -e "$ROOT/usr/lib/libmypaint.so.0"
			readelf -d "$ROOT/usr/lib/libmypaint.so.0" | grep -q 'libjson-c'
			test -f "$ROOT/usr/lib/girepository-1.0/MyPaint-1.6.typelib"
			test ! -e "$ROOT/usr/lib/libmypaint-gegl.so.0"
		]],
		gegl = [[
			readelf -d "$ROOT/usr/lib/libmypaint-gegl.so.0" | grep -q 'libgegl-0.4'
			test -f "$ROOT/usr/lib/girepository-1.0/MyPaintGegl-1.6.typelib"
		]],
		-- A program built with the staged headers strokes a fixed tiled
		-- surface with the default brush. It links the build tree's
		-- library: this stage has only the .so link.
		dev = [[
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libmypaint)" = "$VER"
			test -f "$ROOT/usr/include/libmypaint-gegl/mypaint-gegl-surface.h"
			test -f "$ROOT/usr/lib/pkgconfig/libmypaint-gegl.pc"
			cat > mypaint-test.c <<'C'
#include <libmypaint/mypaint-brush.h>
#include <libmypaint/mypaint-fixed-tiled-surface.h>
#include <stddef.h>
int main(void)
{
	MyPaintBrush *brush = mypaint_brush_new();
	mypaint_brush_from_defaults(brush);
	MyPaintFixedTiledSurface *s = mypaint_fixed_tiled_surface_new(64, 64);
	MyPaintSurface *surface = (MyPaintSurface *)s;
	mypaint_surface_begin_atomic(surface);
	mypaint_brush_stroke_to(brush, surface, 10, 10, 1, 0, 0, 0.1);
	mypaint_brush_stroke_to(brush, surface, 50, 50, 1, 0, 0, 0.1);
	mypaint_surface_end_atomic(surface, NULL);
	mypaint_brush_unref(brush);
	mypaint_surface_unref(surface);
	return 0;
}
C
			gcc -I"$ROOT/usr/include" mypaint-test.c -o mypaint-test \
				-L"$SRC/.libs" -lmypaint
			LD_LIBRARY_PATH="$SRC/.libs" ./mypaint-test
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
