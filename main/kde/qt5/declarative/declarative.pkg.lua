local version = ZOI.VERSION or "5.15.19"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Qt's last open-source 5.15 release tarball; the hash matches Fedora's
-- sources file (SHA512). Qt does not sign its tarballs.
local sha512 =
	"3a39260ab3ce93c2bc56e2de97df0c8b188c58d27920040bb15c5509f48af41ded102430580db54b7523891d0c80699a295ad04a58c9192843d87a23e9ce7d3f"

-- As Arch Linux builds it: QtQml and QtQuick for Qt 5 with the QML tools
-- (with -qt5 links) and fat LTO static helper libraries. Split as
-- @main/kde/qt5/base:
--   main: the libraries, plugins, QML modules and tools
--   dev:  headers, .so links, CMake packages, pkg-config files and mkspecs
--         and the static helper libraries

metadata({
	name = "declarative",
	repo = "main/kde/qt5",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Classes for QML and JavaScript languages (Qt 5)",
	website = "https://www.qt.io",
	git = "https://invent.kde.org/qt/qt/qtdeclarative",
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
			"qml",
			"qml-qt5",
			"qmlcachegen",
			"qmlcachegen-qt5",
			"qmleasing",
			"qmleasing-qt5",
			"qmlformat",
			"qmlformat-qt5",
			"qmlimportscanner",
			"qmlimportscanner-qt5",
			"qmllint",
			"qmllint-qt5",
			"qmlmin",
			"qmlmin-qt5",
			"qmlplugindump",
			"qmlplugindump-qt5",
			"qmlpreview",
			"qmlpreview-qt5",
			"qmlprofiler",
			"qmlprofiler-qt5",
			"qmlscene",
			"qmlscene-qt5",
			"qmltestrunner",
			"qmltestrunner-qt5",
			"qmltime",
			"qmltime-qt5",
			"qmltyperegistrar",
			"qmltyperegistrar-qt5",
		},
		dev = {},
	},
	sub_provides = {
		main = {
			"libQt5Qml.so",
			"libQt5QmlModels.so",
			"libQt5QmlWorkerScript.so",
			"libQt5Quick.so",
			"libQt5QuickParticles.so",
			"libQt5QuickShapes.so",
			"libQt5QuickTest.so",
			"libQt5QuickWidgets.so",
		},
		dev = {},
	},
	replaces = { "@main/kde/qt5-declarative<=5.15.18" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libQt5Qml.so.5", "libQt5Quick.so.5" },
			hints = { dnf = "qt5-qtdeclarative", pacman = "qt5-declarative" },
		},
	},
	tags = { "qt", "qt5", "c++", "library", "qml", "quick" },
	sources = {
		{
			url = "https://download.qt.io/archive/qt/"
				.. version:match("^%d+%.%d+")
				.. "/"
				.. version
				.. "/submodules/qtdeclarative-everywhere-opensource-src-"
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
					"zoi:@core/python",
					"zoi:@core/vulkan-headers",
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
					"zoi:@main/kde/qt5/base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qt5/base:dev",
					"zoi:@main/kde/qt5/declarative",
				},
			},
		},
	},
})

local src = "qtdeclarative-everywhere-src-" .. version
local dev_files = {
	"usr/include/qt",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
	"usr/lib/qt/mkspecs",
	"usr/lib/libQt5*.so",
	"usr/lib/libQt5*.prl",
	"usr/lib/libQt5*.a",
}

function build()
	once.run("built", function()
		-- As Arch Linux: fat LTO objects in the static helper libraries.
		sh.run(
			[[
			mkdir -p build
			cd build
			qmake "../$SRC" CONFIG+=fat-static-lto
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
		# The tools also as <tool>-qt5, as Arch Linux.
		for b in "$ROOT"/usr/bin/*; do
			ln -s "$(basename "$b")" "$b-qt5"
		done
	]]
	)
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end
	local dir = sub == "main" and "qt5-declarative" or ("qt5-declarative-" .. sub)
	sh.run([[install -Dm644 "$SRC"/LICENSE* -t "$ROOT/usr/share/licenses/$DIR"]], { SRC = src, DIR = dir })
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged qml runs a QML file offscreen with the staged modules.
		main = [[
			test -e "$ROOT/usr/lib/libQt5Qml.so.5"
			test -e "$ROOT/usr/lib/libQt5Quick.so.5"
			readelf -d "$ROOT/usr/lib/libQt5Qml.so.5" | grep -q 'libQt5Core\.so\.5'
			test -f "$ROOT/usr/lib/qt/qml/QtQuick.2/qmldir"
			test -f "$ROOT/usr/lib/qt/qml/QtQml/qmldir"
			cat > t.qml <<-'EOF'
			import QtQml 2.15
			QtObject { Component.onCompleted: { console.log("zoi-" + (6 * 7)); Qt.quit() } }
			EOF
			# Without a terminal Qt logs to the journal.
			export QT_FORCE_STDERR_LOGGING=1
			LD_LIBRARY_PATH="$ROOT/usr/lib" QT_QPA_PLATFORM=offscreen QML2_IMPORT_PATH="$ROOT/usr/lib/qt/qml" "$ROOT/usr/bin/qml" t.qml 2>&1 | grep -q zoi-42
			test -L "$ROOT/usr/bin/qml-qt5"
			test ! -e "$ROOT/usr/include/qt"
		]],
		dev = [[
			test -f "$ROOT/usr/include/qt/QtQuick/QQuickItem"
			test -f "$ROOT/usr/lib/cmake/Qt5Quick/Qt5QuickConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion Qt5Quick)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
