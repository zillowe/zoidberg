local version = ZOI.VERSION or "5.15.18"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Qt's last open-source 5.15 release tarball; the hash matches Fedora's
-- sources file (SHA512). Qt does not sign its tarballs.
local sha512 =
	"9e0d07a4a91eb6dd1bde6b211bae2b64f2035a28176c277adb86ab5d3a281c7740930dc304db94990c1d2277ef54d17b934f99326413719626fb161b612c033f"

-- As Arch Linux builds it: the Wayland platform plugin, QtWaylandClient and
-- QtWaylandCompositor for Qt 5, so Qt 5 applications run natively in a
-- Wayland session. Split as @main/kde/qt5/base:
--   main: the libraries, plugins, QML modules and tools
--   dev:  headers, .so links, CMake packages, pkg-config files and mkspecs

metadata({
	name = "wayland",
	repo = "main/kde/qt5",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Provides APIs for Wayland (Qt 5)",
	website = "https://www.qt.io",
	git = "https://invent.kde.org/qt/qt/qtwayland",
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
		main = {
			"qtwaylandscanner",
		},
		dev = {},
	},
	sub_provides = {
		main = {
			"libQt5WaylandClient.so",
			"libQt5WaylandCompositor.so",
		},
		dev = {},
	},
	replaces = { "@main/kde/qt5-wayland<=5.15.18" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libQt5WaylandClient.so.5" },
			hints = { dnf = "qt5-qtwayland", pacman = "qt5-wayland" },
		},
	},
	tags = { "qt", "qt5", "c++", "library", "wayland" },
	sources = {
		{
			url = "https://download.qt.io/archive/qt/"
				.. version:match("^%d+%.%d+")
				.. "/"
				.. version
				.. "/submodules/qtwayland-everywhere-opensource-src-"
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
					"zoi:@core/libxkbcommon",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/vulkan-headers",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libxcomposite:dev",
					-- Qt 5's mkspecs link everything that uses X11 with -lXext.
					"zoi:@core/xorg/libxext:dev",
					"zoi:@main/kde/qt5/base:dev",
					"zoi:@main/kde/qt5/declarative:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/mesa",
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
					"zoi:@core/libxkbcommon",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libxcomposite",
					"zoi:@main/kde/qt5/base",
					"zoi:@main/kde/qt5/declarative",
					"zoi:@main/libglvnd",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qt5/base:dev",
					"zoi:@main/kde/qt5/declarative:dev",
					"zoi:@main/kde/qt5/wayland",
				},
			},
		},
	},
})

local src = "qtwayland-everywhere-src-" .. version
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
	local dir = sub == "main" and "qt5-wayland" or ("qt5-wayland-" .. sub)
	sh.run([[install -Dm644 "$SRC"/LICENSE* -t "$ROOT/usr/share/licenses/$DIR"]], { SRC = src, DIR = dir })
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged libraries link QtCore; the plugins and QML modules are in
		-- place.
		main = [[
			test -e "$ROOT/usr/lib/libQt5WaylandClient.so.5"
			test -e "$ROOT/usr/lib/libQt5WaylandCompositor.so.5"
			readelf -d "$ROOT/usr/lib/libQt5WaylandClient.so.5" | grep -q 'libQt5Core\.so\.5'
			test -f "$ROOT/usr/lib/qt/plugins/platforms/libqwayland-generic.so"
			test -f "$ROOT/usr/lib/qt/plugins/platforms/libqwayland-egl.so"
			test -f "$ROOT/usr/lib/qt/plugins/wayland-shell-integration/libxdg-shell.so"
			readelf -d "$ROOT/usr/lib/libQt5WaylandClient.so.5" | grep -q 'libwayland-client'
			test ! -e "$ROOT/usr/include/qt"
		]],
		dev = [[
			test -f "$ROOT/usr/include/qt/QtWaylandClient/QtWaylandClient"
			test -f "$ROOT/usr/lib/cmake/Qt5WaylandClient/Qt5WaylandClientConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion Qt5WaylandClient)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
