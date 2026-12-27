local version = ZOI.VERSION or "6.12.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Qt's release tarball; the hash matches Fedora's sources file (SHA512).
-- Arch Linux builds the same release from the git tag. Qt does not sign
-- its tarballs.
local sha512 =
	"8423f3239c62c5b7ed1edaef352e39717311b19098703032b32842694aa92152a507d97dd2227182db595832df863c51a108a4c55ac2ea792f95354818e1bb96"

-- As Arch Linux builds it: QtScxml, QtStateMachine, their QML modules (Qt
-- Quick at build time), the ECMAScript data model and qscxmlc. Split as
-- Fedora splits it:
--   main: the libraries, plugins, QML modules and tools
--   dev:  headers, .so links, CMake packages, pkg-config files, mkspecs,
--         metatypes and module descriptions

metadata({
	name = "scxml",
	repo = "main/kde/qt6",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Static and runtime integration of SCXML models into Qt6 code",
	website = "https://www.qt.io",
	git = "https://code.qt.io/qt/qtscxml",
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
		main = {},
		dev = {},
	},
	sub_provides = {
		main = {
			"libQt6Scxml.so",
			"libQt6ScxmlQml.so",
			"libQt6StateMachine.so",
			"libQt6StateMachineQml.so",
		},
		dev = {},
	},
	replaces = { "@main/kde/qt6-scxml<=6.12.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libQt6Scxml.so.6", "libQt6StateMachine.so.6" },
			hints = { dnf = "qt6-qtscxml", pacman = "qt6-scxml" },
		},
	},
	tags = { "qt", "qt6", "c++", "library", "statemachine", "scxml" },
	sources = {
		{
			url = "https://download.qt.io/official_releases/qt/"
				.. version:match("^%d+%.%d+")
				.. "/"
				.. version
				.. "/submodules/qtscxml-everywhere-src-"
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
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/kde/qt6/base",
				},
				optional = {
					"zoi:@main/kde/qt6/declarative: QML bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/scxml",
				},
			},
		},
	},
})

local src = "qtscxml-everywhere-src-" .. version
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
	local dir = sub == "main" and "qt6-scxml" or ("qt6-scxml-" .. sub)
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
			test -e "$ROOT/usr/lib/libQt6Scxml.so.6"
			test -e "$ROOT/usr/lib/libQt6StateMachine.so.6"
			readelf -d "$ROOT/usr/lib/libQt6Scxml.so.6" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/qml/QtScxml/qmldir"
			test -f "$ROOT/usr/lib/qt6/plugins/scxmldatamodel/libqscxmlecmascriptdatamodel.so"
			test -x "$ROOT/usr/lib/qt6/qscxmlc"
			test ! -e "$ROOT/usr/include/qt6"
		]],
		dev = [[
			test -f "$ROOT/usr/include/qt6/QtScxml/QScxmlStateMachine"
			test -f "$ROOT/usr/lib/cmake/Qt6Scxml/Qt6ScxmlConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion Qt6Scxml)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
