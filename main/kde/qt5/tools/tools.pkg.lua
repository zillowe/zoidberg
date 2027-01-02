local version = ZOI.VERSION or "5.15.19"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Qt's last open-source 5.15 release tarball; the hash matches Fedora's
-- sources file (SHA512). Qt does not sign its tarballs.
local sha512 =
	"846d482874260174cd36828faa1ebd7ea08612d22e0eca45db449bde3b47e68fb9fdb22f0dac60d582772cd74f634a0a141ff2b356f5fe79f387c919ba3a3988"

-- As Arch Linux builds it: Qt 5's Designer, Assistant, Linguist and the
-- translation tools, qdbus, qdbusviewer, pixeltool, qtdiag, qtpaths and
-- the QtHelp, QtDesigner and QtUiTools libraries, with -qt5 links and fat
-- LTO static helper libraries. One difference: qdoc is not built. Qt
-- 5.15's qdoc predates the Clang in @core/llvm (23), and nothing on the
-- desktop builds Qt 5 documentation. Split as @main/kde/qt5/base:
--   main: the libraries, plugins, QML modules and tools
--   dev:  headers, .so links, CMake packages, pkg-config files and mkspecs
--         and the static helper libraries (QtUiTools)

metadata({
	name = "tools",
	repo = "main/kde/qt5",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A cross-platform application and UI framework (Development Tools, QtHelp; Qt 5)",
	website = "https://www.qt.io",
	git = "https://invent.kde.org/qt/qt/qttools",
	license = "(LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only) AND GPL-3.0-only WITH Qt-GPL-exception-1.0",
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
			"assistant",
			"assistant-qt5",
			"designer",
			"designer-qt5",
			"lconvert",
			"lconvert-qt5",
			"linguist",
			"linguist-qt5",
			"lprodump",
			"lprodump-qt5",
			"lrelease",
			"lrelease-qt5",
			"lrelease-pro",
			"lrelease-pro-qt5",
			"lupdate",
			"lupdate-qt5",
			"lupdate-pro",
			"lupdate-pro-qt5",
			"pixeltool",
			"pixeltool-qt5",
			"qcollectiongenerator",
			"qcollectiongenerator-qt5",
			"qdbus",
			"qdbus-qt5",
			"qdbusviewer",
			"qdbusviewer-qt5",
			"qdistancefieldgenerator",
			"qdistancefieldgenerator-qt5",
			"qhelpgenerator",
			"qhelpgenerator-qt5",
			"qtattributionsscanner",
			"qtattributionsscanner-qt5",
			"qtdiag",
			"qtdiag-qt5",
			"qtpaths",
			"qtpaths-qt5",
			"qtplugininfo",
			"qtplugininfo-qt5",
		},
		dev = {},
	},
	sub_provides = {
		main = {
			"libQt5Designer.so",
			"libQt5DesignerComponents.so",
			"libQt5Help.so",
		},
		dev = {},
	},
	replaces = { "@main/kde/qt5-tools<=5.15.18" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libQt5Help.so.5" },
			hints = { dnf = "qt5-qttools", pacman = "qt5-tools" },
		},
	},
	tags = { "qt", "qt5", "c++", "library", "tools", "i18n" },
	sources = {
		{
			url = "https://download.qt.io/archive/qt/"
				.. version:match("^%d+%.%d+")
				.. "/"
				.. version
				.. "/submodules/qttools-everywhere-opensource-src-"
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
					"zoi:@core/vulkan-headers",
					"zoi:@main/kde/qt5/base:dev",
					"zoi:@main/kde/qt5/declarative:dev",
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
					"zoi:@core/hicolor-icon-theme",
					"zoi:@main/kde/qt5/base",
				},
				optional = {
					"zoi:@main/kde/qt5/declarative: for qdistancefieldgenerator",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qt5/base:dev",
					"zoi:@main/kde/qt5/tools",
				},
			},
		},
	},
})

local src = "qttools-everywhere-src-" .. version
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
	local dir = sub == "main" and "qt5-tools" or ("qt5-tools-" .. sub)
	sh.run([[install -Dm644 "$SRC"/LICENSE* -t "$ROOT/usr/share/licenses/$DIR"]], { SRC = src, DIR = dir })
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged translation tools compile a catalog.
		main = [[
			test -e "$ROOT/usr/lib/libQt5Help.so.5"
			test -e "$ROOT/usr/lib/libQt5Designer.so.5"
			readelf -d "$ROOT/usr/lib/libQt5Help.so.5" | grep -q 'libQt5Core\.so\.5'
			cat > t.ts <<-'EOF'
			<?xml version="1.0" encoding="utf-8"?>
			<!DOCTYPE TS>
			<TS version="2.1" language="de_DE">
			<context><name>Zoi</name><message><source>Hello</source><translation>Hallo</translation></message></context>
			</TS>
			EOF
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/lrelease" t.ts -qm t.qm
			test -s t.qm
			test -L "$ROOT/usr/bin/lrelease-qt5"
			test ! -e "$ROOT/usr/include/qt"
		]],
		dev = [[
			test -f "$ROOT/usr/include/qt/QtHelp/QHelpEngine"
			test -f "$ROOT/usr/lib/cmake/Qt5Help/Qt5HelpConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion Qt5Help)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/Qt5LinguistTools/Qt5LinguistToolsConfig.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
