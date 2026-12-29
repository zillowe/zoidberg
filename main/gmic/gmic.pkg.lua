local version = ZOI.VERSION or "4.1.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's source tarball (G'MIC with G'MIC-Qt, CImg and the generated
-- community standard library); the hash is the sha256 Arch Linux's
-- PKGBUILD pins for it. Upstream publishes no signature.
local sha256 = "75edac80b2ea682612fb59f746f27a699e63ea478a0ab4cc35548922508a53cc"

-- G'MIC, GREYC's image processing framework, as Arch Linux builds it: the
-- shared library (with OpenMP, PNG, JPEG, TIFF, FFTW, curl and X11
-- display support), the gmic command-line tool linked to it, its manual
-- page and bash completion, and G'MIC-Qt twice, as Arch: the standalone
-- gmic_qt program and the GIMP 3 plug-in. Arch also passes ENABLE_OPENCV
-- and lists OpenCV, OpenEXR and GraphicsMagick: upstream's CMake build
-- (since 4.0) no longer looks for them, so they are not dependencies here.
-- Arch's opencv-5.patch is for OpenCV 5 (@main/opencv is 4.x) and unused.
-- No test suite: test() runs the staged tools. Krita's G'MIC plugin is
-- @main/kde/krita-plugin-gmic (its own source, as Arch's krita-plugin-gmic).
--   main: libgmic, gmic, the colour LUTs [gmic]
--   dev:  gmic.h, gmic.cpp (which gmic.h includes), the .so link and the
--         CMake package
--   qt:   gmic_qt, the standalone G'MIC-Qt (Arch ships it in gmic)
--   gimp: the GIMP 3 plug-in [gimp-plugin-gmic]

metadata({
	name = "gmic",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GREYC's Magic for Image Computing: image processing framework",
	long_description = [[
G'MIC processes images. G'MIC-Qt is its graphical interface.

- Hundreds of filters and effects, in groups and with a search
- A preview that follows the settings of a filter
- Favorites, which keep a filter with its settings

G'MIC-Qt opens pictures in a window of its own, and is also there as a plug-in for GIMP. `gmic` applies the filters on the command line.
]],
	screenshots = {
		{ url = "https://gmic.eu/img/ui_gmicqt.jpg", caption = "A filter and its preview" },
	},
	categories = { "create" },
	website = "https://gmic.eu/",
	git = "https://github.com/GreycLab/gmic",
	license = "CECILL-C",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Tschumperlé and the GREYC laboratory",
		website = "https://gmic.eu/",
	},
	sub_packages = { "main", "dev", "qt", "gimp" },
	main_subs = { "main" },
	sub_bins = {
		main = { "gmic" },
		dev = {},
		qt = { "gmic_qt" },
		gimp = {},
	},
	sub_provides = {
		main = { "libgmic.so" },
		dev = {},
		qt = {},
		gimp = {},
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
			libs = { "libgmic.so.1" },
			commands = { "gmic" },
			hints = { dnf = "gmic", pacman = "gmic", apt = "gmic" },
		},
		qt = {
			commands = { "gmic_qt" },
			hints = { dnf = "gmic-qt", pacman = "gmic", apt = "gmic-qt" },
		},
		gimp = {
			hints = { dnf = "gmic-gimp", pacman = "gimp-plugin-gmic", apt = "gimp-gmic" },
		},
	},
	tags = {
		"c++",
		"library",
		"cli",
		"graphics",
		"image-processing",
		"qt",
	},
	ci = { tags = { ["linux-amd64"] = "saas-linux-2xlarge-amd64", linux = "saas-linux-2xlarge-amd64" }, timeout = "3h" },
	sources = {
		{
			url = {
				"https://gmic.eu/files/source/gmic_" .. version .. ".tar.gz",
				"https://gmic.eu/get_file.php?file=source/gmic_" .. version .. ".tar.gz",
			},
			name = "gmic_" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/fftw:dev",
					"zoi:@core/gcc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					-- G'MIC-Qt's translations (make and lrelease)
					"zoi:@core/make",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/zlib",
					"zoi:@main/gimp:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/tools:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/fftw:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libgomp",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff",
					"zoi:@core/xorg/libx11",
					"zoi:@core/zlib",
				},
				optional = {
					"zoi:@main/gmic:qt: the G'MIC-Qt interface",
				},
			},
			dev = {
				required = {
					"zoi:@main/gmic",
				},
			},
			qt = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/fftw:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libgomp",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libpng",
					"zoi:@core/xorg/libx11",
					"zoi:@core/zlib",
					"zoi:@main/gmic",
					"zoi:@main/kde/qt6/base",
				},
			},
			gimp = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/fftw:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libgomp",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libpng",
					"zoi:@core/xorg/libx11",
					"zoi:@core/zlib",
					"zoi:@main/babl",
					"zoi:@main/gegl",
					"zoi:@main/gimp",
					"zoi:@main/gmic",
					"zoi:@main/kde/qt6/base",
				},
			},
		},
	},
})

local src = "gmic-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgmic.so",
	"usr/lib/cmake",
}
local qt_files = {
	"usr/bin/gmic_qt",
	"usr/share/applications",
	"usr/share/icons",
}
local gimp_files = { "usr/lib/gimp" }

function prepare()
	-- CImg.h and the community library are in the tarball: without them
	-- G'MIC-Qt's configure would run make, which downloads them.
	sh.run(
		[[
		test -f "$SRC/src/CImg.h"
		test -f "$SRC/src/gmic_stdlib_community.h"
	]],
		{ SRC = src }
	)
end

function build()
	once.run("built", function()
		-- As Arch Linux: the library and the tools linked to it, then
		-- G'MIC-Qt (standalone and for GIMP 3) against a scratch
		-- installation of it. Not stripped at link time (the debug
		-- sub-package does it).
		cmake.configure(src, "build", {
			"-DENABLE_DYNAMIC_LINKING=ON",
			"-DBUILD_LIB_STATIC=OFF",
		})
		cmake.build("build")
		sh.run([[DESTDIR="$PWD/tmp-install" cmake --install build]])
		for _, host in ipairs({ { "build-qt", "none" }, { "build-gimp", "gimp3" } }) do
			sh.run(
				[[
				export LDFLAGS="${LDFLAGS:-} -L$PWD/build"
				cmake -S "$SRC/gmic-qt" -B "$BUILD" -G Ninja \
					-DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib \
					-DCMAKE_BUILD_TYPE=None \
					-DCMAKE_PREFIX_PATH="$PWD/tmp-install/usr" \
					-DENABLE_DYNAMIC_LINKING=ON \
					-DENABLE_STRIP=OFF \
					-DBUILD_WITH_QT6=ON \
					-DGMIC_QT_HOST="$HOST"
			]],
				{ SRC = src, BUILD = host[1], HOST = host[2] }
			)
			cmake.build(host[1])
		end
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	cmake.install("build-qt")
	cmake.install("build-gimp")
	-- As Arch Linux: gmic.cpp (gmic.h includes it), the colour LUTs, and
	-- G'MIC-Qt's icons and desktop entry.
	sh.run(
		[[
		cd "$SRC"
		install -Dm644 src/gmic.cpp -t "$ROOT/usr/include"
		install -Dm644 resources/gmic_cluts.gmz -t "$ROOT/usr/share/gmic"
		for size in 16 32 48 64; do
			install -Dm644 "gmic-qt/icons/application/$size-gmic_qt.png" \
				"$ROOT/usr/share/icons/hicolor/${size}x$size/apps/gmic_qt.png"
		done
		install -Dm644 gmic-qt/icons/application/gmic_qt.svg \
			"$ROOT/usr/share/icons/hicolor/scalable/apps/gmic_qt.svg"
		install -Dm644 gmic-qt/gmic_qt.desktop "$ROOT/usr/share/applications/gmic_qt.desktop"
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove(dev_files)
		files.remove(qt_files)
		files.remove(gimp_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "qt" then
		files.keep(qt_files)
	elseif sub == "gimp" then
		files.keep(gimp_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged tool: an image computed, filtered and written as PNG,
		-- then read back.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			t="$(mktemp -d)"
			"$ROOT/usr/bin/gmic" 64,64,1,3,'x*y' blur 2 normalize 0,255 output "$t/probe.png"
			test -s "$t/probe.png"
			"$ROOT/usr/bin/gmic" input "$t/probe.png" echo '{w},{h},{s}' 2>&1 | grep -q '64,64,3'
			readelf -d "$ROOT/usr/bin/gmic" | grep -q 'libgmic\.so\.1'
			readelf -d "$ROOT/usr/lib/libgmic.so.1" | grep -q 'libfftw3'
			test -f "$ROOT/usr/share/gmic/gmic_cluts.gmz"
			test -f "$ROOT/usr/share/man/man1/gmic.1"
			rm -r "$t"
		]],
		dev = [[
			test -f "$ROOT/usr/include/gmic.h"
			test -f "$ROOT/usr/include/gmic.cpp"
			test -f "$ROOT/usr/lib/cmake/gmic/GmicConfig.cmake"
		]],
		qt = [[
			test -x "$ROOT/usr/bin/gmic_qt"
			readelf -d "$ROOT/usr/bin/gmic_qt" | grep -q 'libQt6Widgets'
			test -f "$ROOT/usr/share/applications/gmic_qt.desktop"
		]],
		gimp = [[
			f="$(find "$ROOT/usr/lib/gimp" -type f -name gmic_gimp_qt)"
			test -x "$f"
			readelf -d "$f" | grep -q 'libgimp-3'
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
