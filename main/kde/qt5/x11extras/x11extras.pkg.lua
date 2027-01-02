local version = ZOI.VERSION or "5.15.19"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Qt's last open-source 5.15 release tarball; the hash matches Fedora's
-- sources file (SHA512). Qt does not sign its tarballs.
local sha512 =
	"43957b548032173cc85a1eaa79f192348959248d2306575239e94999b4cf61724464ccf7409ba59950c031912c5d0f62f7c244feec22b58bedc534ab45d734bb"

-- As Arch Linux builds it: QtX11Extras for Qt 5 (QX11Info). Split as
-- @main/kde/qt5/base:
--   main: the libraries, plugins, QML modules and tools
--   dev:  headers, .so links, CMake packages, pkg-config files and mkspecs

metadata({
	name = "x11extras",
	repo = "main/kde/qt5",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Provides platform-specific APIs for X11 (Qt 5)",
	website = "https://www.qt.io",
	git = "https://invent.kde.org/qt/qt/qtx11extras",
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
			"libQt5X11Extras.so",
		},
		dev = {},
	},
	replaces = { "@main/kde/qt5-x11extras<=5.15.18" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libQt5X11Extras.so.5" },
			hints = { dnf = "qt5-qtx11extras", pacman = "qt5-x11extras" },
		},
	},
	tags = { "qt", "qt5", "c++", "library", "x11" },
	sources = {
		{
			url = "https://download.qt.io/archive/qt/"
				.. version:match("^%d+%.%d+")
				.. "/"
				.. version
				.. "/submodules/qtx11extras-everywhere-opensource-src-"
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
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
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
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxcb",
					"zoi:@main/kde/qt5/base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qt5/base:dev",
					"zoi:@main/kde/qt5/x11extras",
				},
			},
		},
	},
})

local src = "qtx11extras-everywhere-src-" .. version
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
	local dir = sub == "main" and "qt5-x11extras" or ("qt5-x11extras-" .. sub)
	sh.run([[install -Dm644 "$SRC"/LICENSE* -t "$ROOT/usr/share/licenses/$DIR"]], { SRC = src, DIR = dir })
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged libraries link QtCore; the plugins and QML modules are in
		-- place.
		main = [[
			test -e "$ROOT/usr/lib/libQt5X11Extras.so.5"
			readelf -d "$ROOT/usr/lib/libQt5X11Extras.so.5" | grep -q 'libQt5Core\.so\.5'
			test ! -e "$ROOT/usr/include/qt"
		]],
		dev = [[
			test -f "$ROOT/usr/include/qt/QtX11Extras/QX11Info"
			test -f "$ROOT/usr/lib/cmake/Qt5X11Extras/Qt5X11ExtrasConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion Qt5X11Extras)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
