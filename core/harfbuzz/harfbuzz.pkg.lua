local version = ZOI.VERSION or "15.2.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (SHA512) for upstream's release tarball.
-- Upstream does not sign the tarball (Arch Linux builds the signed git tag,
-- which needs a checkout).
local sha512 =
	"8fc95eef4bd90768532f481f0ec9a0a90a7f1fefecb28965ec4f9f1018df0c175403cc7e9fa2ae0626123c8b0193414b4d31f7ce5628cb073b3ee00c780074ff"

-- As Arch Linux builds it (C++17; FreeType, GLib and GObject, Graphite2,
-- ICU, PNG and zlib; the subset, raster, vector and GPU libraries; Cairo
-- and chafa for hb-view; the introspection data, the API reference
-- (gtk-doc) and the utilities' manual pages (help2man)), split as Arch
-- Linux splits it:
--   main:  libharfbuzz and its subset, GObject, raster, vector and GPU
--          libraries, with the headers, pkg-config files and the HarfBuzz
--          GIR and typelib (which @main/pango's GIR includes)
--   cairo: libharfbuzz-cairo (Arch's harfbuzz-cairo), so main does not
--          pull in Cairo
--   icu:   libharfbuzz-icu (ICU's Unicode functions), so main does not pull
--          in ICU
--   utils: hb-view, hb-shape, hb-subset, hb-info and the other
--          command-line tools, with their manual pages
--   docs:  the API reference (Arch's harfbuzz-docs)
-- The utilities include the GPU rasterizer demo (hb-gpu, with @main/glfw,
-- @main/glew and libglvnd's OpenGL), as Arch Linux's harfbuzz-utils. As
-- there, -fexceptions is taken out of the C++ flags: upstream builds without
-- exceptions and links libharfbuzz with the C compiler, without libstdc++.
--
-- FreeType: harfbuzz is built against @core/freetype2, which loads
-- HarfBuzz at run time (-Dharfbuzz=dynamic), so the two do not
-- build-depend on each other. @main/cairo and @main/graphite do not use
-- HarfBuzz either.
--
-- Build cycle (utils only): hb-view's chafa output links @main/chafa, chafa
-- links @main/librsvg, and librsvg links @main/pango, which links this
-- package. The very first build must break it: build harfbuzz with
-- -Dchafa=disabled, then pango, librsvg and chafa, then this recipe as is.

-- First build: while true, the build goes without @main/chafa (hb-view
-- has no terminal output, -Dchafa=disabled; see the build cycle above).
-- The dependencies only the full build has are wrapped in
-- full_build_only(...), last in their lists. Set false after the first
-- publish (history rewrite second pass).
local first_build = true

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

metadata({
	name = "harfbuzz",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "OpenType text shaping engine",
	website = "https://harfbuzz.github.io/",
	git = "https://github.com/harfbuzz/harfbuzz",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Behdad Esfahbod, Khaled Hosny and the HarfBuzz contributors",
		website = "https://harfbuzz.github.io/",
	},
	sub_packages = { "main", "cairo", "icu", "utils", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		cairo = {},
		icu = {},
		utils = { "hb-gpu", "hb-info", "hb-shape", "hb-subset", "hb-view" },
		docs = {},
	},
	sub_provides = {
		main = {
			"libharfbuzz.so",
			"libharfbuzz-gobject.so",
			"libharfbuzz-gpu.so",
			"libharfbuzz-raster.so",
			"libharfbuzz-subset.so",
			"libharfbuzz-vector.so",
		},
		cairo = { "libharfbuzz-cairo.so" },
		icu = { "libharfbuzz-icu.so" },
		utils = {},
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
			libs = { "libharfbuzz.so.0", "libharfbuzz-subset.so.0" },
			hints = { dnf = "harfbuzz", pacman = "harfbuzz" },
		},
		cairo = {
			libs = { "libharfbuzz-cairo.so.0" },
			hints = { dnf = "harfbuzz-cairo", pacman = "harfbuzz-cairo" },
		},
		icu = {
			libs = { "libharfbuzz-icu.so.0" },
			hints = { dnf = "harfbuzz-icu", pacman = "harfbuzz-icu" },
		},
		utils = {
			commands = { "hb-shape", "hb-subset" },
			hints = { dnf = "harfbuzz-utils", pacman = "harfbuzz-utils" },
		},
	},
	tags = { "c++", "library", "font", "text", "shaping" },
	sources = {
		{
			url = "https://github.com/harfbuzz/harfbuzz/releases/download/"
				.. version
				.. "/harfbuzz-"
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
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					-- the utilities' manual pages
					"zoi:@core/help2man",
					"zoi:@core/icu",
					"zoi:@core/libpng",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					-- upstream's test runners
					"zoi:@core/python",
					"zoi:@core/zlib",
					"zoi:@main/cairo:dev",
					-- the GPU demo (hb-gpu)
					"zoi:@main/glew:dev",
					"zoi:@main/glfw:dev",
					"zoi:@main/graphite",
					"zoi:@main/libglvnd",
					-- hb-view's terminal output (see the build cycle at
					-- the top)
					full_build_only("zoi:@main/chafa:dev"),
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libpng",
					"zoi:@core/zlib",
					"zoi:@main/graphite",
				},
				optional = {
					"zoi:@core/harfbuzz:utils: hb-view, hb-shape and the other utilities",
				},
			},
			cairo = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/harfbuzz",
					"zoi:@main/cairo",
				},
			},
			icu = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/harfbuzz",
					"zoi:@core/icu",
				},
			},
			utils = {
				required = {
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/harfbuzz",
					"zoi:@core/harfbuzz:cairo",
					"zoi:@main/cairo",
					"zoi:@main/glew",
					"zoi:@main/glfw",
					"zoi:@main/libglvnd",
					full_build_only("zoi:@main/chafa"),
				},
			},
		},
	},
})

local src = "harfbuzz-" .. version
-- What cairo, icu, utils and docs take from the installation (Arch Linux's
-- _pick lists).
local cairo_files = {
	"usr/lib/libharfbuzz-cairo.so*",
	"usr/lib/pkgconfig/harfbuzz-cairo.pc",
	"usr/include/harfbuzz/hb-cairo.h",
}
local icu_files = {
	"usr/lib/libharfbuzz-icu.so*",
	"usr/lib/pkgconfig/harfbuzz-icu.pc",
	"usr/include/harfbuzz/hb-icu.h",
}
local utils_files = { "usr/bin", "usr/share/man/man1" }
local docs_files = { "usr/share/gtk-doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dcpp_std=c++17",
			"-Dfreetype=enabled",
			"-Dglib=enabled",
			"-Dgobject=enabled",
			"-Dicu=enabled",
			"-Dpng=enabled",
			"-Dzlib=enabled",
			"-Dgraphite2=enabled",
			"-Dcairo=enabled",
			first_build and "-Dchafa=disabled" or "-Dchafa=enabled",
			"-Dgpu_demo=enabled",
			"-Dintrospection=enabled",
			"-Ddocs=enabled",
			"-Dtests=enabled",
		})
		sh.run(
			[[meson configure build "-Dcpp_args=$(printf '%s ' "${CPPFLAGS:-}" "$CXXFLAGS" | sed 's/-fexceptions//g')"]]
		)
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(cairo_files)
		files.remove(icu_files)
		files.remove(utils_files)
		files.remove(docs_files)
	elseif sub == "cairo" then
		files.keep(cairo_files)
	elseif sub == "icu" then
		files.keep(icu_files)
	elseif sub == "utils" then
		files.keep(utils_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check(), in a private TMPDIR),
		-- then the staged libraries.
		main = [[
			mkdir -p tmp
			TMPDIR="$PWD/tmp" meson test -C build --print-errorlogs --no-rebuild
			rm -r tmp
			test -e "$ROOT/usr/lib/libharfbuzz.so.0"
			test -e "$ROOT/usr/lib/libharfbuzz-subset.so.0"
			test ! -e "$ROOT/usr/lib/libharfbuzz-icu.so.0"
			test ! -e "$ROOT/usr/lib/libharfbuzz-cairo.so.0"
			readelf -d "$ROOT/usr/lib/libharfbuzz.so.0" | grep -q 'libfreetype'
			readelf -d "$ROOT/usr/lib/libharfbuzz.so.0" | grep -q 'NEEDED.*\[libgraphite2\.so'
			grep -q '#define HAVE_GRAPHITE2 1' build/config.h
			test -f "$ROOT/usr/share/gir-1.0/HarfBuzz-0.0.gir"
			test -f "$ROOT/usr/lib/girepository-1.0/HarfBuzz-0.0.typelib"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion harfbuzz)" = "$VER"
		]],
		cairo = [[
			readelf -d "$ROOT/usr/lib/libharfbuzz-cairo.so.0" | grep -q 'NEEDED.*\[libcairo\.so'
			test -f "$ROOT/usr/include/harfbuzz/hb-cairo.h"
			test -f "$ROOT/usr/lib/pkgconfig/harfbuzz-cairo.pc"
		]],
		icu = [[
			test -e "$ROOT/usr/lib/libharfbuzz-icu.so.0"
			test -f "$ROOT/usr/include/harfbuzz/hb-icu.h"
		]],
		-- hb-shape shapes a string and hb-view renders it to PNG through
		-- Cairo, with upstream's test font and the just-built libraries.
		utils = [[
			test -x "$ROOT/usr/bin/hb-shape"
			font="$(ls "$SRC"/test/api/fonts/*.ttf | head -1)"
			export LD_LIBRARY_PATH="$PWD/build/src"
			"$ROOT/usr/bin/hb-shape" "$font" 'abc' | grep -q '^\['
			out="$(mktemp "$PWD/hb-view.XXXXXX")"
			"$ROOT/usr/bin/hb-view" --output-format=png -o "$out" "$font" 'abc'
			head -c 8 "$out" | od -An -c | grep -q 'P   N   G'
			rm -f "$out"
			if [ "$FIRST_BUILD" = 0 ]; then
				readelf -d "$ROOT/usr/bin/hb-view" | grep -q 'NEEDED.*\[libchafa'
			fi
			# The GPU demo needs a display; it links GLFW and GLEW.
			readelf -d "$ROOT/usr/bin/hb-gpu" | grep -q 'NEEDED.*\[libglfw'
			readelf -d "$ROOT/usr/bin/hb-gpu" | grep -q 'NEEDED.*\[libGLEW'
			test -f "$ROOT/usr/share/man/man1/hb-view.1"
			test -f "$ROOT/usr/share/man/man1/hb-shape.1"
		]],
		docs = [[
			test -f "$ROOT/usr/share/gtk-doc/html/harfbuzz/index.html"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], {
			SRC = src,
			VER = version,
			FIRST_BUILD = first_build and "1" or "0",
		})
	end
	return true
end
