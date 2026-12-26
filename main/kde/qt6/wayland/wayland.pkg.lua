local version = ZOI.VERSION or "6.12.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Qt's release tarball; the hash matches Fedora's sources file (SHA512).
-- Arch Linux builds the same release from the git tag. Qt does not sign
-- its tarballs.
local sha512 =
	"c4e0ab9a8d27dcb5c7328e8f28fc9d404e67cfbb9f3cef7df25b5c6e81e1b9a816e82e7a29d249d0b17b62f8955b5e9f394c58ad5c98b9ea0b1d2249d48c515a"

-- As Arch Linux builds it: the Qt Wayland Compositor libraries and QML
-- module, the compositor's buffer integrations and the client-side
-- decoration plugin (the Wayland client and platform plugin are in
-- @main/kde/qt6/base since Qt 6.10). Split as Fedora splits it:
--   main: the libraries, plugins, QML modules and tools
--   dev:  headers, .so links, CMake packages, pkg-config files, mkspecs,
--         metatypes and module descriptions

metadata({
	name = "wayland",
	repo = "main/kde/qt6",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Provides APIs for Wayland",
	website = "https://www.qt.io",
	git = "https://code.qt.io/qt/qtwayland",
	license = "LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only OR GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Qt Company and the Qt Project",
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
			"libQt6WaylandCompositor.so",
			"libQt6WaylandCompositorXdgShell.so",
			"libQt6WaylandCompositorIviapplication.so",
			"libQt6WaylandCompositorPresentationTime.so",
			"libQt6WaylandCompositorWLShell.so",
			"libQt6WaylandEglCompositorHwIntegration.so",
		},
		dev = {},
	},
	replaces = { "@main/kde/qt6-wayland<=6.12.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libQt6WaylandCompositor.so.6" },
			hints = { dnf = "qt6-qtwayland", pacman = "qt6-wayland" },
		},
	},
	tags = { "qt", "qt6", "c++", "library", "wayland", "compositor" },
	sources = {
		{
			url = "https://download.qt.io/official_releases/qt/"
				.. version:match("^%d+%.%d+")
				.. "/"
				.. version
				.. "/submodules/qtwayland-everywhere-src-"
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
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/libxkbcommon",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vulkan-headers",
					"zoi:@core/wayland",
					-- for EGL/eglplatform.h
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/svg:dev",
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
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/declarative",
					"zoi:@main/kde/qt6/svg",
					"zoi:@main/libglvnd",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/wayland",
				},
			},
		},
	},
})

local src = "qtwayland-everywhere-src-" .. version
local dev_files = {
	"usr/include/qt6",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
	"usr/lib/qt6/metatypes",
	"usr/lib/qt6/mkspecs",
	"usr/lib/qt6/modules",
	"usr/lib/libQt6*.so",
	"usr/lib/libQt6*.prl",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_BUILD_TYPE=RelWithDebInfo",
			"-DCMAKE_MESSAGE_LOG_LEVEL=STATUS",
		})
		cmake.build("build")
	end)
end

--- Installs Qt's license texts (the module's and its bundled code's), as
--- Arch Linux does, into the sub-package's license directory.
local function licenses(sub)
	local dir = sub == "main" and "qt6-wayland" or ("qt6-wayland-" .. sub)
	sh.run([[install -Dm644 "$SRC"/LICENSES/* -t "$ROOT/usr/share/licenses/$DIR"]], { SRC = src, DIR = dir })
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end
	licenses(sub)
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged libraries link QtCore; the plugins, QML modules and tools
		-- are in place.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libQt6WaylandCompositor.so.6"
			readelf -d "$ROOT/usr/lib/libQt6WaylandCompositor.so.6" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/qml/QtWayland/Compositor/qmldir"
			test -f "$ROOT/usr/lib/qt6/plugins/wayland-decoration-client/libadwaita.so"
			readelf -d "$ROOT/usr/lib/libQt6WaylandCompositor.so.6" | grep -q 'libwayland-server'
			test ! -e "$ROOT/usr/include/qt6"
		]],
		dev = [[
			test -f "$ROOT/usr/include/qt6/QtWaylandCompositor/QWaylandCompositor"
			test -f "$ROOT/usr/lib/cmake/Qt6WaylandCompositor/Qt6WaylandCompositorConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion Qt6WaylandCompositor)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
