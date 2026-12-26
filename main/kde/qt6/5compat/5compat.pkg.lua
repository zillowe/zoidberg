local version = ZOI.VERSION or "6.12.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Qt's release tarball; the hash matches Fedora's sources file (SHA512).
-- Arch Linux builds the same release from the git tag. Qt does not sign
-- its tarballs.
local sha512 =
	"6b1903669e321714f2bb41232ed81c0cba10aa5df9ad47b00943407efb10e08a246fde1e5a157967f5ed2d8b21ceda1804166dec6cbd6994d8914c98c39c9df6"

-- As Arch Linux builds it: QtCore5Compat (QTextCodec, QRegExp, ... on the
-- system ICU), and the Qt5Compat.GraphicalEffects QML module (Qt Quick and
-- Qt Shader Tools at build time). Split as Fedora splits it:
--   main: the libraries, plugins, QML modules and tools
--   dev:  headers, .so links, CMake packages, pkg-config files, mkspecs,
--         metatypes and module descriptions

metadata({
	name = "5compat",
	repo = "main/kde/qt6",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Module that contains unsupported Qt 5 APIs",
	website = "https://www.qt.io",
	git = "https://code.qt.io/qt/qt5compat",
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
			"libQt6Core5Compat.so",
		},
		dev = {},
	},
	replaces = { "@main/kde/qt6-5compat<=6.12.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libQt6Core5Compat.so.6" },
			hints = { dnf = "qt6-qt5compat", pacman = "qt6-5compat" },
		},
	},
	tags = { "qt", "qt6", "c++", "library", "compat" },
	sources = {
		{
			url = "https://download.qt.io/official_releases/qt/"
				.. version:match("^%d+%.%d+")
				.. "/"
				.. version
				.. "/submodules/qt5compat-everywhere-src-"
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
					"zoi:@core/icu",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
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
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/icu",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/shadertools",
				},
				optional = {
					"zoi:@main/kde/qt6/declarative: for Qt5Compat.GraphicalEffects",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qt6/5compat",
					"zoi:@main/kde/qt6/base:dev",
				},
			},
		},
	},
})

local src = "qt5compat-everywhere-src-" .. version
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
	local dir = sub == "main" and "qt6-5compat" or ("qt6-5compat-" .. sub)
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
			test -e "$ROOT/usr/lib/libQt6Core5Compat.so.6"
			readelf -d "$ROOT/usr/lib/libQt6Core5Compat.so.6" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/qml/Qt5Compat/GraphicalEffects/qmldir"
			readelf -d "$ROOT/usr/lib/libQt6Core5Compat.so.6" | grep -q 'libicu'
			test ! -e "$ROOT/usr/include/qt6"
		]],
		dev = [[
			test -f "$ROOT/usr/include/qt6/QtCore5Compat/QTextCodec"
			test -f "$ROOT/usr/lib/cmake/Qt6Core5Compat/Qt6Core5CompatConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion Qt6Core5Compat)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
