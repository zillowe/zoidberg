local version = ZOI.VERSION or "5.15.19"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Qt's last open-source 5.15 release tarball; the hash matches Fedora's
-- sources file (SHA512). Qt does not sign its tarballs.
local sha512 =
	"e2f948d52f1285f6869fd65878387d1f34359c2f6591adca3b4049e53bc09a8d9c527d500ed74b39f8459fd79c72eed98988b17537fb89c9f7b04d25895301cc"

-- As Arch Linux builds it: QtSvg for Qt 5, with the SVG image format and
-- icon engine plugins. Split as @main/kde/qt5/base:
--   main: the libraries, plugins, QML modules and tools
--   dev:  headers, .so links, CMake packages, pkg-config files and mkspecs

metadata({
	name = "svg",
	repo = "main/kde/qt5",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Classes for displaying the contents of SVG files (Qt 5)",
	website = "https://www.qt.io",
	git = "https://invent.kde.org/qt/qt/qtsvg",
	license = "LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Qt Company, the Qt Project and the KDE Community",
		website = "https://www.qt.io",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = {
			"libQt5Svg.so",
		},
		dev = {},
	},
	replaces = { "@main/kde/qt5-svg<=5.15.18" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libQt5Svg.so.5" },
			hints = { dnf = "qt5-qtsvg", pacman = "qt5-svg" },
		},
	},
	tags = { "qt", "qt5", "c++", "library", "svg" },
	sources = {
		{
			url = "https://download.qt.io/archive/qt/"
				.. version:match("^%d+%.%d+")
				.. "/"
				.. version
				.. "/submodules/qtsvg-everywhere-opensource-src-"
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
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
					"zoi:@main/kde/qt5/base:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/zlib",
					"zoi:@main/kde/qt5/base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qt5/base:dev",
					"zoi:@main/kde/qt5/svg",
				},
			},
		},
	},
})

local src = "qtsvg-everywhere-src-" .. version
local dev_files = {
	"usr/include/qt",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
	"usr/lib/qt/mkspecs",
	"usr/lib/libQt5*.so",
	"usr/lib/libQt5*.prl",
}

function build()
	once.run("built", function()
		sh.run(
			[[
			mkdir -p build
			cd build
			qmake "../$SRC"
			make -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run(
		[[
		make -C build INSTALL_ROOT="$ROOT" install
		# The .prl files name the build directory (as Arch Linux, drop it).
		find "$ROOT/usr/lib" -type f -name '*.prl' -exec sed -i -e '/^QMAKE_PRL_BUILD_DIR/d' {} \;
	]]
	)
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end
	local dir = sub == "main" and "qt5-svg" or ("qt5-svg-" .. sub)
	sh.run([[install -Dm644 "$SRC"/LICENSE* -t "$ROOT/usr/share/licenses/$DIR"]], { SRC = src, DIR = dir })
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged libraries link QtCore; the plugins and QML modules are in
		-- place.
		main = [[
			test -e "$ROOT/usr/lib/libQt5Svg.so.5"
			readelf -d "$ROOT/usr/lib/libQt5Svg.so.5" | grep -q 'libQt5Core\.so\.5'
			test -f "$ROOT/usr/lib/qt/plugins/imageformats/libqsvg.so"
			test -f "$ROOT/usr/lib/qt/plugins/iconengines/libqsvgicon.so"
			test ! -e "$ROOT/usr/include/qt"
		]],
		dev = [[
			test -f "$ROOT/usr/include/qt/QtSvg/QSvgRenderer"
			test -f "$ROOT/usr/lib/cmake/Qt5Svg/Qt5SvgConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion Qt5Svg)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
