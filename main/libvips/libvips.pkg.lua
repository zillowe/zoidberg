local version = ZOI.VERSION or "8.19.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset); the hash matches
-- Arch Linux's PKGBUILD and Alpine Linux's APKBUILD (sha512). Upstream
-- signs nothing.
local sha512 =
	"668538ae53a6d8a5557e8ffee8aa3e09ff4eab09c3644fab5538fc99512643ae1abcac12b77f6ee3aa6e84c47391c903c27bd1b3db77e7c0e07020e2902bc946"
local series = version:match("^(%d+%.%d+)")

-- A demand-driven image processing library (AppStream's compose tool,
-- @main/appstream, renders icons and screenshots with it), as Arch Linux
-- builds it: the C and C++ libraries, the vips tools and manual pages,
-- the introspection data and Vala bindings, the API reference
-- (gi-docgen), and the loaders and savers for JPEG, PNG, GIF, WebP, TIFF,
-- JPEG 2000, OpenEXR, SVG (librsvg), camera raw (LibRaw), EXIF, ICC
-- profiles (Little CMS), FFTW, archives (libarchive), text (Pango and
-- Cairo), Highway SIMD and Orc, FITS (cfitsio), GIF saving (cgif), palette
-- quantisation (libimagequant) and MATLAB files (matio), plus the HEIF,
-- JPEG XL, ImageMagick, PDF (poppler-glib) and whole-slide (OpenSlide)
-- loaders as modules. The modules are their own
-- sub-packages, as Alpine Linux splits them, so the library does not
-- require those libraries (Arch Linux ships them in libvips with the
-- libraries as optional dependencies):
--   main:   libvips, libvips-cpp, the tools and typelib [libvips]
--   dev:    headers, .so links, pkg-config files, GIR and Vala bindings
--   heif:   the HEIF/AVIF module
--   jxl:    the JPEG XL module
--   magick: the ImageMagick module
--   poppler: the PDF module
--   openslide: the whole-slide image module
--   docs:   the API reference and the C++ API reference (Doxygen, with
--           Graphviz's diagrams) [libvips-docs]
-- NIfTI, PDFium, UltraHDR and quantizr (libimagequant serves) are off as
-- in Arch Linux. libpng serves PNG (no libspng, as in Arch Linux). Upstream's
-- tests run in test() as Arch Linux's check() runs them: the C tests, then
-- the Python test suite through pyvips against the built library.

-- First build: while true, test() goes without @main/python/pyvips (and
-- pytest): the Python test suite is skipped, the C tests and the staged
-- tools' checks still run. pyvips builds against this package, a cycle
-- among packages never published before.
-- The dependencies only the full build has are wrapped in
-- full_build_only(...), last in their lists. Set false after the first
-- publish (history rewrite second pass).
local first_build = false

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

metadata({
	name = "libvips",
	repo = "main",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "A fast image processing library with low memory needs",
	website = "https://www.libvips.org/",
	git = "https://github.com/libvips/libvips",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "John Cupitt, Kleis Auke Wolthuizen, Lovell Fuller and the libvips contributors",
		website = "https://www.libvips.org/",
	},
	sub_packages = { "main", "dev", "heif", "jxl", "magick", "poppler", "openslide", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "vips", "vipsedit", "vipsheader", "vipsthumbnail", "vipsprofile" },
		dev = {},
		heif = {},
		jxl = {},
		magick = {},
		poppler = {},
		openslide = {},
		docs = {},
	},
	sub_provides = {
		main = { "libvips.so", "libvips-cpp.so" },
		dev = {},
		heif = {},
		jxl = {},
		magick = {},
		poppler = {},
		openslide = {},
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
			libs = { "libvips.so.42", "libvips-cpp.so.42" },
			commands = { "vips" },
			hints = { dnf = "vips", pacman = "libvips", apt = "libvips42t64" },
		},
	},
	tags = { "c", "c++", "library", "image", "graphics" },
	sources = {
		{
			url = "https://github.com/libvips/libvips/releases/download/v" .. version .. "/vips-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/doxygen",
					"zoi:@core/expat",
					"zoi:@core/fftw:dev",
					"zoi:@core/fontconfig",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/highway:dev",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libarchive",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libjxl:dev",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libwebp:dev",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/openjpeg2:dev",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					"zoi:@core/zlib",
					"zoi:@main/cairo:dev",
					"zoi:@main/cfitsio:dev",
					"zoi:@main/cgif:dev",
					"zoi:@main/graphviz",
					"zoi:@main/imagemagick:dev",
					"zoi:@main/libexif:dev",
					"zoi:@main/libheif:dev",
					"zoi:@main/libimagequant:dev",
					"zoi:@main/libraw:dev",
					"zoi:@main/librsvg:dev",
					"zoi:@main/matio:dev",
					"zoi:@main/openexr:dev",
					"zoi:@main/openslide:dev",
					"zoi:@main/orc:dev",
					"zoi:@main/pango:dev",
					"zoi:@main/poppler:dev",
					"zoi:@main/poppler:glib",
					-- The test suite.
					"zoi:@core/bc",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/expat",
					"zoi:@core/fftw:libs",
					"zoi:@core/fontconfig",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/highway",
					"zoi:@core/lcms2",
					"zoi:@core/libarchive",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff",
					"zoi:@core/libwebp",
					"zoi:@core/openjpeg2",
					"zoi:@core/zlib",
					"zoi:@main/cairo",
					"zoi:@main/cfitsio",
					"zoi:@main/cgif",
					"zoi:@main/libexif",
					"zoi:@main/libimagequant",
					"zoi:@main/libraw",
					"zoi:@main/librsvg",
					"zoi:@main/matio",
					"zoi:@main/openexr",
					"zoi:@main/orc",
					"zoi:@main/pango",
				},
				optional = {
					"zoi:@core/python:for vipsprofile",
					"zoi:@main/libvips:heif:HEIF and AVIF images",
					"zoi:@main/libvips:jxl:JPEG XL images",
					"zoi:@main/libvips:magick:images ImageMagick reads",
					"zoi:@main/libvips:poppler:PDF documents",
					"zoi:@main/libvips:openslide:whole-slide microscopy images",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/libvips",
					-- Its .pc files require these.
					"zoi:@core/fftw:dev",
					"zoi:@core/highway:dev",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libwebp:dev",
					"zoi:@core/openjpeg2:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/cfitsio:dev",
					"zoi:@main/cgif:dev",
					"zoi:@main/libexif:dev",
					"zoi:@main/libimagequant:dev",
					"zoi:@main/libraw:dev",
					"zoi:@main/librsvg:dev",
					"zoi:@main/matio:dev",
					"zoi:@main/openexr:dev",
					"zoi:@main/pango:dev",
				},
			},
			heif = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/libheif",
					"zoi:@main/libvips",
				},
			},
			jxl = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libjxl",
					"zoi:@main/libvips",
				},
			},
			magick = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/imagemagick",
					"zoi:@main/libvips",
				},
			},
			poppler = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/cairo",
					"zoi:@main/libvips",
					"zoi:@main/poppler:glib",
				},
			},
			openslide = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/libvips",
					"zoi:@main/openslide",
				},
			},
			docs = {},
		},
	},
	-- The Python test suite. pyvips itself depends on libvips: it is only
	-- installed for test(), from the published package (none before the
	-- first build, see the top). (The whole group: an empty list would
	-- not be a list.)
	test = full_build_only({
		required = {
			"zoi:@core/python/pytest",
			"zoi:@main/python/pyvips",
		},
	}),
})

local src = "vips-" .. version
local modules = "usr/lib/vips-modules-" .. series
local module_files = {
	heif = { modules .. "/vips-heif.so" },
	jxl = { modules .. "/vips-jxl.so" },
	magick = { modules .. "/vips-magick.so" },
	poppler = { modules .. "/vips-poppler.so" },
	openslide = { modules .. "/vips-openslide.so" },
}
local dev_files = {
	"usr/include",
	"usr/lib/libvips.so",
	"usr/lib/libvips-cpp.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local docs_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Ddocs=true",
			"-Dcpp-docs=true",
			"-Dvapi=true",
			"-Dintrospection=enabled",
			"-Dmodules=enabled",
			"-Dexamples=false",
			"-Dnifti=disabled",
			"-Dpdfium=disabled",
			"-Duhdr=disabled",
			"-Dcfitsio=enabled",
			"-Dcgif=enabled",
			"-Dimagequant=enabled",
			"-Dquantizr=disabled",
			"-Dmatio=enabled",
			"-Dopenslide=enabled",
			"-Dspng=disabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if module_files[sub] then
		files.keep(module_files[sub])
	else
		for _, paths in pairs(module_files) do
			files.remove(paths)
		end
		if sub == "main" then
			files.remove(dev_files)
			files.remove(docs_files)
		elseif sub == "dev" then
			files.keep(dev_files)
		elseif sub == "docs" then
			files.keep(docs_files)
		end
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check(): the C tests, then the
		-- pyvips suite, without the text tests, against the built library),
		-- then an image made, converted and thumbnailed with the staged
		-- tools.
		main = [[
			meson test -C build --print-errorlogs
			# The pyvips suite needs pyvips (not on the first build).
			if [ "$FIRST_BUILD" = 0 ]; then
				LD_LIBRARY_PATH="$PWD/build/libvips" python3 -m pytest -p no:cacheprovider \
					-k "not test_text" -sv --log-cli-level=WARNING "$SRC/test/test-suite"
			fi
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/vips" --version | grep -F "$VER"
			"$ROOT/usr/bin/vips" black vips-test.png 64 48
			"$ROOT/usr/bin/vips" copy vips-test.png vips-test.webp
			"$ROOT/usr/bin/vipsthumbnail" vips-test.webp -s 16 -o vips-thumb.jpg
			test "$("$ROOT/usr/bin/vipsheader" -f width vips-thumb.jpg)" = 16
			test -s "$ROOT/usr/lib/girepository-1.0/Vips-8.0.typelib"
			test -e "$ROOT/usr/lib/libvips-cpp.so.42"
			"$ROOT/usr/bin/vips" -l | grep -q 'VipsForeignLoadSvg'
			# FITS, MATLAB, GIF saving (cgif) and palette quantisation.
			"$ROOT/usr/bin/vips" -l | grep -q 'VipsForeignLoadFits'
			"$ROOT/usr/bin/vips" -l | grep -q 'VipsForeignLoadMat'
			"$ROOT/usr/bin/vips" copy vips-test.png vips-test.gif
			"$ROOT/usr/bin/vips" pngsave vips-test.png vips-pal.png --palette
			test "$("$ROOT/usr/bin/vipsheader" -f width vips-test.gif)" = 64
			for n in libcfitsio libcgif libimagequant libmatio; do
				readelf -d "$ROOT/usr/lib/libvips.so.42" | grep -q "NEEDED.*$n"
			done
			ls "$ROOT"/usr/share/man/man1/vips.1* >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/vips/vips.h"
			test -f "$ROOT/usr/include/vips/vips8"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion vips)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Vips-8.0.gir"
		]],
		heif = [[readelf -d "$ROOT/$MODULES/vips-heif.so" | grep -q 'libheif']],
		jxl = [[readelf -d "$ROOT/$MODULES/vips-jxl.so" | grep -q 'libjxl']],
		magick = [[readelf -d "$ROOT/$MODULES/vips-magick.so" | grep -q 'libMagickCore']],
		poppler = [[readelf -d "$ROOT/$MODULES/vips-poppler.so" | grep -q 'libpoppler-glib']],
		openslide = [[readelf -d "$ROOT/$MODULES/vips-openslide.so" | grep -q 'libopenslide']],
		docs = [[
			find "$ROOT/usr/share/doc" -name index.html | grep -q .
			test -s "$ROOT/usr/share/doc/vips-cpp/html/index.html"
		]],
	}
	sh.run(checks[sub], {
		SRC = src,
		VER = version,
		MODULES = modules,
		FIRST_BUILD = first_build and "1" or "0",
	})
	return true
end
