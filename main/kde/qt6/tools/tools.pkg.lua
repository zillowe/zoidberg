local version = ZOI.VERSION or "6.12.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Qt's release tarball; the hash matches Fedora's sources file (SHA512).
-- Arch Linux builds the same release from the git tag. Qt does not sign
-- its tarballs.
local sha512 =
	"9eebc066a27f7c2eb6141df58ad289482617bc3a3ef27c47a4f9828fbf4e3ff603c24115a80f964862507401cdda4fc3e63124313c2ff94182354c298f75fab5"

-- As Arch Linux builds it: Qt Designer, Assistant, Linguist and the
-- translation tools (lupdate, lrelease, lconvert, ...), qdoc and lupdate's
-- C++ parser on Clang/LLVM, qdbus and qdbusviewer, pixeltool, qtdiag,
-- qtplugininfo, qdistancefieldgenerator, the QtHelp, QtUiTools and
-- QtDesigner libraries, with the desktop entries. One difference: Arch
-- Linux checks out a newer qlitehtml (Assistant's HTML viewer) to build it
-- on the system litehtml 0.10; the release tarball's qlitehtml is older,
-- so Assistant uses the litehtml bundled with it, as Fedora builds it.
-- Split as Fedora splits it:
--   main: the libraries, plugins, QML modules and tools
--   dev:  headers, .so links, CMake packages, pkg-config files, mkspecs,
--         metatypes and module descriptions

metadata({
	name = "tools",
	repo = "main/kde/qt6",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A cross-platform application and UI framework (Development Tools, QtHelp)",
	title = "Qt Tools",
	long_description = "The programs for developing with Qt: Designer draws windows and dialogs, Linguist translates applications, Assistant shows the documentation, and the D-Bus viewer inspects services.",
	categories = { "develop" },
	website = "https://www.qt.io",
	git = "https://code.qt.io/qt/qttools",
	license = "LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only OR GPL-3.0-only WITH Qt-GPL-exception-1.0",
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
		main = { "assistant6", "designer6", "kmap2qmap6", "lcheck6", "lconvert6", "linguist6", "lrelease-pro6", "lrelease6", "ltext2id6", "lupdate-pro6", "lupdate6", "pixeltool6", "qdbus6", "qdbusviewer6", "qdistancefieldgenerator6", "qdoc6", "qtdiag6", "qtplugininfo6" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libQt6Designer.so",
			"libQt6DesignerComponents.so",
			"libQt6Help.so",
			"libQt6UiTools.so",
		},
		dev = {},
	},
	replaces = { "@main/kde/qt6-tools<=6.12.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- Designer, Assistant, Linguist and qdoc (against Clang): the largest runner.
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
			libs = { "libQt6Help.so.6" },
			hints = { dnf = "qt6-qttools", pacman = "qt6-tools" },
		},
	},
	tags = { "qt", "qt6", "c++", "library", "tools", "i18n", "designer" },
	sources = {
		{
			url = "https://download.qt.io/official_releases/qt/"
				.. version:match("^%d+%.%d+")
				.. "/"
				.. version
				.. "/submodules/qttools-everywhere-src-"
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
					"zoi:@core/llvm",
					"zoi:@core/llvm:clang",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vulkan-headers",
					"zoi:@core/zstd",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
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
					"zoi:@core/llvm:clang-libs",
					"zoi:@core/llvm:libs",
					"zoi:@core/zstd",
					"zoi:@main/kde/qt6/base",
				},
				optional = {
					"zoi:@main/kde/qt6/declarative: for qdistancefieldgenerator, qdoc and lupdate on QML",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/tools",
				},
			},
		},
	},
})

local src = "qttools-everywhere-src-" .. version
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
			"-DQT_INSTALL_XDG_DESKTOP_ENTRIES=ON",
		})
		cmake.build("build")
	end)
end

--- Installs Qt's license texts (the module's and its bundled code's), as
--- Arch Linux does, into the sub-package's license directory.
local function licenses(sub)
	local dir = sub == "main" and "qt6-tools" or ("qt6-tools-" .. sub)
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
		-- The staged translation tools compile a catalog; qdoc and lupdate run
		-- against Clang.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libQt6Help.so.6"
			test -e "$ROOT/usr/lib/libQt6UiTools.so.6"
			test -e "$ROOT/usr/lib/libQt6Designer.so.6"
			readelf -d "$ROOT/usr/lib/libQt6Help.so.6" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/lib/qt6/qhelpgenerator"
			test -x "$ROOT/usr/lib/qt6/bin/lrelease"
			test -x "$ROOT/usr/lib/qt6/bin/lupdate"
			test -x "$ROOT/usr/lib/qt6/bin/qdoc"
			cat > t.ts <<-'EOF'
			<?xml version="1.0" encoding="utf-8"?>
			<!DOCTYPE TS>
			<TS version="2.1" language="de_DE">
			<context><name>Zoi</name><message><source>Hello</source><translation>Hallo</translation></message></context>
			</TS>
			EOF
			QT_QPA_PLATFORM=offscreen "$ROOT/usr/lib/qt6/bin/lrelease" t.ts -qm t.qm
			test -s t.qm
			"$ROOT/usr/lib/qt6/bin/lconvert" -i t.qm -o back.ts
			grep -q Hallo back.ts
			"$ROOT/usr/lib/qt6/bin/qdoc" --version | grep -q "$VER"
			readelf -d "$ROOT/usr/lib/qt6/bin/qdoc" | grep -q 'libclang'
			test -f "$ROOT/usr/share/applications/designer.desktop"
			test ! -e "$ROOT/usr/include/qt6"
		]],
		dev = [[
			test -f "$ROOT/usr/include/qt6/QtHelp/QHelpEngine"
			test -f "$ROOT/usr/lib/cmake/Qt6Help/Qt6HelpConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion Qt6Help)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/Qt6LinguistTools/Qt6LinguistToolsConfig.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
