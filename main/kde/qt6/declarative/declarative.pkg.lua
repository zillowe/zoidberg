local version = ZOI.VERSION or "6.12.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Qt's release tarball; the hash matches Fedora's sources file (SHA512).
-- Arch Linux builds the same release from the git tag. Qt does not sign
-- its tarballs.
local sha512 =
	"6b821b935ff58d132f6a3a9fed6dfe0c6035b326c18bdf009e66806fad9cc7a522b51f0c4bcaeb2cfd7383d52669edc0ebbe7ec3f2f918ac16400a9fa1c17d2f"

-- As Arch Linux builds it: QtQml, QtQuick, Qt Quick Controls, Dialogs,
-- Layouts, Shapes, Effects, Particles, the Labs modules, the QML tools
-- (qml, qmlls, qmllint, qmlformat, qmlcachegen, ...) and svgtoqml (Qt SVG
-- at build time). Split as Fedora splits it:
--   main: the libraries, plugins, QML modules and tools
--   dev:  headers, .so links, CMake packages, pkg-config files, mkspecs,
--         metatypes and module descriptions
--         and the static tooling libraries (QmlDom, QmlLint, ...)

metadata({
	name = "declarative",
	repo = "main/kde/qt6",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Classes for QML and JavaScript languages",
	website = "https://www.qt.io",
	git = "https://code.qt.io/qt/qtdeclarative",
	license = "LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only",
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
		main = { "qml6", "qmleasing6", "qmlls6", "qmlpreview6", "qmlscene6" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libQt6Qml.so",
			"libQt6Quick.so",
			"libQt6QuickControls2.so",
			"libQt6QuickWidgets.so",
			"libQt6QmlModels.so",
			"libQt6QuickTemplates2.so",
			"libQt6QuickLayouts.so",
			"libQt6QuickDialogs2.so",
			"libQt6QuickShapes.so",
			"libQt6QuickTest.so",
			"libQt6QmlCompiler.so",
			"libQt6QmlCore.so",
			"libQt6QuickEffects.so",
			"libQt6QuickParticles.so",
			"libQt6QuickVectorImage.so",
			"libQt6LabsPlatform.so",
			"libQt6LabsSettings.so",
			"libQt6LabsFolderListModel.so",
			"libQt6QmlWorkerScript.so",
			"libQt6QmlLocalStorage.so",
			"libQt6QmlXmlListModel.so",
			"libQt6QmlNetwork.so",
			"libQt6QmlMeta.so",
		},
		dev = {},
	},
	replaces = { "@main/kde/qt6-declarative<=6.12.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- QtQml and QtQuick with every Quick Controls style: the largest runner.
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
			libs = { "libQt6Qml.so.6", "libQt6Quick.so.6" },
			hints = { dnf = "qt6-qtdeclarative", pacman = "qt6-declarative" },
		},
	},
	tags = { "qt", "qt6", "c++", "library", "qml", "quick", "gui" },
	sources = {
		{
			url = "https://download.qt.io/official_releases/qt/"
				.. version:match("^%d+%.%d+")
				.. "/"
				.. version
				.. "/submodules/qtdeclarative-everywhere-src-"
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
					"zoi:@core/python",
					"zoi:@core/vulkan-headers",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/languageserver",
					"zoi:@main/kde/qt6/shadertools:dev",
					"zoi:@main/kde/qt6/svg:dev",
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
					"zoi:@main/kde/qt6/base",
				},
				optional = {
					"zoi:@main/kde/qt6/svg: for QtQuickVectorImage and svgtoqml",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative",
					"zoi:@main/kde/qt6/languageserver",
				},
			},
		},
	},
})

local src = "qtdeclarative-everywhere-src-" .. version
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
		-- As Arch Linux: the static helper libraries keep regular object
		-- code next to LTO bytecode.
		sh.run([[cmake -S "$SRC" -B build -DCMAKE_CXX_FLAGS="${CXXFLAGS:-} -ffat-lto-objects"]], { SRC = src })
		cmake.build("build")
	end)
end

--- Installs Qt's license texts (the module's and its bundled code's), as
--- Arch Linux does, into the sub-package's license directory.
local function licenses(sub)
	local dir = sub == "main" and "qt6-declarative" or ("qt6-declarative-" .. sub)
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
		-- The staged qml runs a QML file offscreen with the staged modules.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libQt6Qml.so.6"
			test -e "$ROOT/usr/lib/libQt6Quick.so.6"
			test -e "$ROOT/usr/lib/libQt6QuickControls2.so.6"
			readelf -d "$ROOT/usr/lib/libQt6Qml.so.6" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/qml/QtQuick/qmldir"
			test -f "$ROOT/usr/lib/qt6/qml/QtQuick/Controls/qmldir"
			test -f "$ROOT/usr/lib/qt6/qml/QtQml/qmldir"
			test -x "$ROOT/usr/lib/qt6/qmlcachegen"
			test -x "$ROOT/usr/lib/qt6/qmltyperegistrar"
			test -x "$ROOT/usr/lib/qt6/qmlimportscanner"
			test -x "$ROOT/usr/lib/qt6/bin/qmllint"
			test -x "$ROOT/usr/lib/qt6/bin/qmlformat"
			cat > t.qml <<-'EOF'
			import QtQml
			QtObject { Component.onCompleted: { console.log("zoi-" + (6 * 7)); Qt.quit() } }
			EOF
			# Without a terminal Qt logs to the journal.
			export QT_FORCE_STDERR_LOGGING=1
			QT_QPA_PLATFORM=offscreen QML_IMPORT_PATH="$ROOT/usr/lib/qt6/qml" QML2_IMPORT_PATH="$ROOT/usr/lib/qt6/qml" "$ROOT/usr/lib/qt6/bin/qml" t.qml 2>&1 | grep -q zoi-42
			"$ROOT/usr/lib/qt6/bin/qmllint" t.qml
			test ! -e "$ROOT/usr/include/qt6"
		]],
		dev = [[
			test -f "$ROOT/usr/include/qt6/QtQuick/QQuickItem"
			test -f "$ROOT/usr/lib/cmake/Qt6Quick/Qt6QuickConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion Qt6Quick)" = "$VER"
			test -f "$ROOT/usr/lib/libQt6QmlDom.a"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
