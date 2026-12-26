local version = ZOI.VERSION or "6.12.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Qt's release tarball; the hash matches Fedora's sources file (SHA512).
-- Arch Linux builds the same release from the git tag. Qt does not sign
-- its tarballs.
local sha512 =
	"e2944e9f1b2af51db84aa91e7623c482b651fb7fbea59da8c26a4ebd558d96092e9201c34f725e087f464c36211f51412e14e4b1fc0c2a8045a32dfe1740c311"

-- As Arch Linux builds it: Qt Quick 3D, its helpers, particles, effects,
-- asset import (the assimp plugin on the system assimp), Qt Quick 3D XR on
-- the system OpenXR loader, and the tools (balsam, materialeditor,
-- shadergen, ...). Split as Fedora splits it:
--   main: the libraries, plugins, QML modules and tools
--   dev:  headers, .so links, CMake packages, pkg-config files, mkspecs,
--         metatypes and module descriptions
--         and the bundled Embree static library

metadata({
	name = "qt6-quick3d",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Qt module and API for defining 3D content in Qt Quick",
	website = "https://www.qt.io",
	git = "https://code.qt.io/qt/qtquick3d",
	license = "GPL-3.0-only",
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
			"libQt6Quick3D.so",
			"libQt6Quick3DRuntimeRender.so",
			"libQt6Quick3DUtils.so",
			"libQt6Quick3DAssetImport.so",
			"libQt6Quick3DAssetUtils.so",
			"libQt6Quick3DEffects.so",
			"libQt6Quick3DHelpers.so",
			"libQt6Quick3DHelpersImpl.so",
			"libQt6Quick3DIblBaker.so",
			"libQt6Quick3DParticles.so",
			"libQt6Quick3DParticleEffects.so",
			"libQt6Quick3DGlslParser.so",
			"libQt6Quick3DXr.so",
		},
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- Qt Quick 3D with its bundled Embree and the XR module: the largest runner.
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "5h",
	},
	types = { "source" },
	quiet = { "build" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libQt6Quick3D.so.6" },
			hints = { dnf = "qt6-qtquick3d", pacman = "qt6-quick3d" },
		},
	},
	tags = { "qt", "qt6", "c++", "library", "3d", "qml" },
	sources = {
		{
			url = "https://download.qt.io/official_releases/qt/"
				.. version:match("^%d+%.%d+")
				.. "/"
				.. version
				.. "/submodules/qtquick3d-everywhere-src-"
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
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vulkan-headers",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/zlib",
					"zoi:@main/assimp:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-quicktimeline:dev",
					"zoi:@main/kde/qt6-shadertools:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/openxr:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/zlib",
					"zoi:@main/assimp",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
					"zoi:@main/kde/qt6-quicktimeline",
					"zoi:@main/kde/qt6-shadertools",
					"zoi:@main/libglvnd",
					"zoi:@main/openxr",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-quick3d",
					"zoi:@main/kde/qt6-shadertools:dev",
				},
			},
		},
	},
})

local src = "qtquick3d-everywhere-src-" .. version
local dev_files = {
	"usr/include/qt6",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
	"usr/lib/qt6/metatypes",
	"usr/lib/qt6/mkspecs",
	"usr/lib/qt6/modules",
	"usr/lib/libQt6*.so",
	"usr/lib/libQt6*.prl",
	"usr/lib/libQt6*.a",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_BUILD_TYPE=RelWithDebInfo",
			"-DCMAKE_MESSAGE_LOG_LEVEL=STATUS",
		})
		sh.run([[cmake --build build -j"$(nproc)" >b.log 2>&1 || { grep -a -n -i -A6 'error' b.log | tr -cd '\11\12\40-\176' | cut -c1-300 | head -60; exit 1; }]])
	end)
end

--- Installs Qt's license texts (the module's and its bundled code's), as
--- Arch Linux does, into the sub-package's license directory.
local function licenses(sub)
	local dir = sub == "main" and "qt6-quick3d" or ("qt6-quick3d-" .. sub)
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
			test -e "$ROOT/usr/lib/libQt6Quick3D.so.6"
			test -e "$ROOT/usr/lib/libQt6Quick3DXr.so.6"
			readelf -d "$ROOT/usr/lib/libQt6Quick3D.so.6" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/qml/QtQuick3D/qmldir"
			test -f "$ROOT/usr/lib/qt6/plugins/assetimporters/libassimp.so"
			test -x "$ROOT/usr/lib/qt6/bin/balsam"
			test -x "$ROOT/usr/lib/qt6/bin/shadergen"
			readelf -d "$ROOT/usr/lib/libQt6Quick3DXr.so.6" | grep -q 'libopenxr_loader'
			readelf -d "$ROOT/usr/lib/qt6/plugins/assetimporters/libassimp.so" | grep -q 'libassimp'
			test ! -e "$ROOT/usr/include/qt6"
		]],
		dev = [[
			test -f "$ROOT/usr/include/qt6/QtQuick3D/QQuick3D"
			test -f "$ROOT/usr/lib/cmake/Qt6Quick3D/Qt6Quick3DConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion Qt6Quick3D)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
