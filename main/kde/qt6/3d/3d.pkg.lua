local version = ZOI.VERSION or "6.12.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Qt's release tarball; the hash matches Fedora's sources file (SHA512).
-- Arch Linux builds the same release from the git tag. Qt does not sign
-- its tarballs.
local sha512 =
	"ac3e41c74d0ca5fd26361decbec77be01f49dfef142e5b4d8f05e0cfde6457720311eaa35cda463ec1d288f3e1d97c7f139bc1d1a7288fe021a62880e187eb9e"

-- As Arch Linux builds it: Qt 3D (core, render, input, logic, animation,
-- extras and their Qt Quick modules, Scene2D and Scene3D), the OpenGL and
-- RHI renderers (the RHI one on Qt Shader Tools), the glTF and default
-- geometry loaders and scene parsers, and the assimp scene importer on the
-- system assimp, with Arch Linux's patch (patches/0001-assimp-6.patch,
-- sha256 matches Arch's sha256sums) that lets Qt 3D accept assimp 6.
-- -DFEATURE_qt3d_system_assimp=ON makes the build fail rather than fall
-- back to the bundled copy. Split as Fedora splits it:
--   main: the libraries, plugins and QML modules
--   dev:  headers, .so links, CMake packages, pkg-config files, mkspecs,
--         metatypes and module descriptions

metadata({
	name = "3d",
	repo = "main/kde/qt6",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C++ and QML APIs for easy inclusion of 3D graphics",
	website = "https://www.qt.io",
	git = "https://code.qt.io/qt/qt3d",
	license = "GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Qt Company, KDAB and the Qt Project",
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
			"libQt63DAnimation.so",
			"libQt63DCore.so",
			"libQt63DExtras.so",
			"libQt63DInput.so",
			"libQt63DLogic.so",
			"libQt63DQuick.so",
			"libQt63DQuickAnimation.so",
			"libQt63DQuickExtras.so",
			"libQt63DQuickInput.so",
			"libQt63DQuickLogic.so",
			"libQt63DQuickRender.so",
			"libQt63DQuickScene2D.so",
			"libQt63DQuickScene3D.so",
			"libQt63DRender.so",
		},
		dev = {},
	},
	replaces = { "@main/kde/qt6-3d<=6.12.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			libs = { "libQt63DCore.so.6" },
			hints = { dnf = "qt6-qt3d", pacman = "qt6-3d" },
		},
	},
	tags = { "qt", "qt6", "c++", "library", "3d", "graphics" },
	sources = {
		{
			url = "https://download.qt.io/official_releases/qt/"
				.. version:match("^%d+%.%d+")
				.. "/"
				.. version
				.. "/submodules/qt3d-everywhere-src-"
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
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/shaderc",
					"zoi:@core/vulkan-headers",
					"zoi:@core/vulkan-icd-loader",
					"zoi:@main/assimp:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/shadertools:dev",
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
					"zoi:@main/assimp",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/declarative",
					"zoi:@main/kde/qt6/shadertools",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qt6/3d",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
				},
			},
		},
	},
})

local src = "qt3d-everywhere-src-" .. version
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

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -d "$SRC" -Np1 -i "$p"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_BUILD_TYPE=RelWithDebInfo",
			"-DCMAKE_MESSAGE_LOG_LEVEL=STATUS",
			"-DFEATURE_qt3d_system_assimp=ON",
		})
		cmake.build("build")
	end)
end

--- Installs Qt's license texts (the module's and its bundled code's), as
--- Arch Linux does, into the sub-package's license directory.
local function licenses(sub)
	local dir = sub == "main" and "qt6-3d" or ("qt6-3d-" .. sub)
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
		-- The staged libraries link QtCore; the renderers, the assimp
		-- importer (on the system libassimp) and the QML modules are in
		-- place.
		main = [[
			test -e "$ROOT/usr/lib/libQt63DCore.so.6"
			readelf -d "$ROOT/usr/lib/libQt63DCore.so.6" | grep -q 'libQt6Core\.so\.6'
			p="$ROOT/usr/lib/qt6/plugins"
			test -f "$p/renderers/libopenglrenderer.so"
			test -f "$p/renderers/librhirenderer.so"
			readelf -d "$p/sceneparsers/libassimpsceneimport.so" | grep -q 'libassimp\.so'
			for m in Core Render Input Logic Animation Extras; do
				test -f "$ROOT/usr/lib/qt6/qml/Qt3D/$m/qmldir"
			done
			test -f "$ROOT/usr/lib/qt6/qml/QtQuick/Scene3D/qmldir"
			test ! -e "$ROOT/usr/include/qt6"
		]],
		dev = [[
			test -f "$ROOT/usr/include/qt6/Qt3DCore/QEntity"
			test -f "$ROOT/usr/lib/cmake/Qt63DCore/Qt63DCoreConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion Qt63DCore)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
