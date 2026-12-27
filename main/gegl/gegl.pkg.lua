local version = ZOI.VERSION or "0.4.72"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GIMP's release tarball (download.gimp.org); the hash matches Fedora's
-- sources file (sha512, gegl04). Upstream signs nothing (Arch Linux
-- builds the git tag).
local sha512 =
	"94bdc545a7647491adb6371779ce128d5d03120ae58c849bd76cd2acaab58fd00a0579ce28f0e46d4c171a1f2796ab09d4633c24bd01eabd8b959400cbe6e650"
local series = version:match("^(%d+%.%d+)")

-- GEGL, the graph-based image processing framework GIMP is built on, as
-- Arch Linux builds it: the workshop (experimental) operations on, every
-- operation's dependency found (cairo and Pango text, GdkPixbuf, JasPer,
-- Little CMS, lensfun lens correction, LibRaw, librsvg, libspiro paths,
-- libtiff, libwebp, OpenEXR, Poppler PDF, UMFPACK (SuiteSparse) for
-- seamless cloning, LuaJIT scripted operations, V4L2 capture, the SDL 3
-- display, OpenMP), introspection data, Vala API and the gi-docgen
-- reference. gexiv2 is needed only to build: without mrg, just an example
-- and a tool that are not installed use it. Left off as in Arch Linux: maxflow (not
-- packaged by Arch), mrg (the old microraptor UI) and SDL 2 (SDL 3 is
-- used); libav stays off (its default, as Arch).
-- Upstream's test suite runs in test() and, as Arch Linux's check()
-- (ninja test || :), its result is reported but does not fail the build
-- (some reference images differ with floating-point and library versions);
-- test() then renders through the staged gegl program and introspection.
-- Split into main (the libraries, operations, programs and typelib), dev
-- (headers, .so links, pkg-config files, GIR and vapi) and docs.

metadata({
	name = "gegl",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Graph based image processing framework",
	website = "https://gegl.org/",
	git = "https://gitlab.gnome.org/GNOME/gegl",
	license = "GPL-3.0-or-later AND LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Øyvind Kolås and the GEGL contributors",
		website = "https://gegl.org/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "gegl", "gegl-imgcmp" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgegl-0.4.so", "libgegl-npd-0.4.so", "libgegl-sc-0.4.so" },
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
			libs = { "libgegl-0.4.so.0" },
			hints = { dnf = "gegl04", pacman = "gegl", apt = "libgegl-0.4-0t64" },
		},
	},
	tags = { "c", "library", "graphics", "image-processing" },
	sources = {
		{
			url = {
				"https://download.gimp.org/pub/gegl/" .. series .. "/gegl-" .. version .. ".tar.xz",
				"https://src.fedoraproject.org/repo/pkgs/gegl04/gegl-"
					.. version
					.. ".tar.xz/sha512/"
					.. sha512
					.. "/gegl-"
					.. version
					.. ".tar.xz",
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
					"zoi:@core/gettext",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/json-glib:dev",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libwebp:dev",
					"zoi:@core/luajit",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/sdl3:dev",
					"zoi:@core/v4l-utils:dev",
					"zoi:@core/vala",
					"zoi:@main/babl:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gexiv2:dev",
					"zoi:@main/graphviz",
					"zoi:@main/jasper:dev",
					"zoi:@main/lensfun:dev",
					"zoi:@main/libraw:dev",
					"zoi:@main/librsvg:dev",
					"zoi:@main/libspiro:dev",
					"zoi:@main/openexr:dev",
					"zoi:@main/pango:dev",
					"zoi:@main/poppler:dev",
					"zoi:@main/poppler:glib",
					"zoi:@main/python/pygobject",
					"zoi:@main/suitesparse:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libgomp",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/json-glib",
					"zoi:@core/lcms2",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff",
					"zoi:@core/libwebp",
					"zoi:@core/luajit",
					"zoi:@main/babl",
					"zoi:@main/cairo",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/jasper",
					"zoi:@main/lensfun",
					"zoi:@main/libraw",
					"zoi:@main/librsvg",
					"zoi:@main/libspiro",
					"zoi:@main/openexr",
					"zoi:@main/pango",
					"zoi:@main/poppler:glib",
					"zoi:@main/suitesparse",
				},
				optional = {
					"zoi:@core/sdl3:the SDL 3 display operation",
					"zoi:@core/v4l-utils:video capture (the v4l2 operation)",
					"zoi:@main/graphviz:gegl-introspect's graphs",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@core/json-glib:dev",
					"zoi:@main/babl:dev",
					"zoi:@main/gegl",
				},
			},
			docs = {},
		},
	},
})

local src = "gegl-" .. version
-- Not libgegl-npd-0.4.so and libgegl-sc-0.4.so: libraries without a version
-- in their name, which operations in main load (as Fedora).
local dev_files = {
	"usr/include",
	"usr/lib/libgegl-0.4.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local doc_files = { "usr/share/doc" }

-- Upstream's commit 8de190fd, not in a release yet: 0.4.72 looks only for
-- gexiv2 0.14's pkg-config name and API, @main/gexiv2 is 0.16.
function prepare()
	once.run("prepared", function()
		sh.run([[patch -Np1 -d "$SRC" -i "$PKGLUADIR/patches/0001-support-gexiv2-0.16.patch"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dworkshop=true",
			"-Dmrg=disabled",
			"-Dmaxflow=disabled",
			"-Dsdl2=disabled",
			"-Dsdl1=disabled",
			"-Dlibav=disabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(doc_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(doc_files)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LESSER")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (their result reported, as Arch Linux's check());
		-- then the staged gegl program renders a checkerboard through a
		-- blur and saves it as PNG, and the staged typelib lists operations
		-- from the optional dependencies.
		main = [==[
			meson test -C build --print-errorlogs || echo "upstream tests failed (reported only, as Arch Linux's check())"
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			export GEGL_PATH="$ROOT/usr/lib/gegl-0.4"
			"$ROOT/usr/bin/gegl" -o cb.png -- gegl:checkerboard x=8 y=8 gegl:crop width=64 height=64 gegl:gaussian-blur std-dev-x=2 std-dev-y=2
			head -c 8 cb.png | grep -q PNG
			ls "$GEGL_PATH"/*.so >/dev/null
			# Every library the operations need is in here or a dependency.
			for f in "$GEGL_PATH"/*.so "$ROOT"/usr/lib/libgegl-*.so*; do
				if ldd "$f" | grep 'not found'; then
					echo "missing for $f" >&2
					exit 1
				fi
			done
			GI_TYPELIB_PATH="$ROOT/usr/lib/girepository-1.0" python3 - <<'PY'
import gi
gi.require_version('Gegl', '0.4')
from gi.repository import Gegl
Gegl.init(None)
ops = set(Gegl.list_operations())
for op in ('gegl:png-save', 'gegl:exr-load', 'gegl:raw-load', 'gegl:svg-load', 'gegl:pdf-load',
           'gegl:lens-correct', 'gegl:matting-levin', 'gegl:jp2-load', 'gegl:webp-save',
           'gegl:tiff-save', 'gegl:text'):
    assert op in ops, op
Gegl.exit()
PY
		]==],
		dev = [[
			test -f "$ROOT/usr/include/gegl-0.4/gegl.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gegl-0.4)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Gegl-0.4.gir"
			test -f "$ROOT/usr/share/vala/vapi/gegl-0.4.vapi"
		]],
		docs = [[ls "$ROOT"/usr/share/doc/*/index.html >/dev/null]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
