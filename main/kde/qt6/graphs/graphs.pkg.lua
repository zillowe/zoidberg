local version = ZOI.VERSION or "6.12.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Qt's release tarball; the hash matches Fedora's sources file (SHA512).
-- Arch Linux builds the same release from the git tag. Qt does not sign
-- its tarballs.
local sha512 =
	"08a632a60f1339d8673bcc6d3516ab150782c9e1f9a5affa12a74c0def1cb8b41a96207f9633b3c1756a42b8ef26f3370531fc980c6b5680310cb2ccfd685177"

-- As Arch Linux builds it: QtGraphs (2D and 3D, on Qt Quick 3D), its
-- widgets and QML modules. Split as Fedora splits it:
--   main: the libraries, plugins, QML modules and tools
--   dev:  headers, .so links, CMake packages, pkg-config files, mkspecs,
--         metatypes and module descriptions

metadata({
	name = "graphs",
	repo = "main/kde/qt6",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Qt Graphs for data visualization",
	website = "https://www.qt.io",
	git = "https://code.qt.io/qt/qtgraphs",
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
			"libQt6Graphs.so",
			"libQt6GraphsWidgets.so",
			"libQt6Graphs2DImpl.so",
		},
		dev = {},
	},
	replaces = { "@main/kde/qt6-graphs<=6.12.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libQt6Graphs.so.6" },
			hints = { dnf = "qt6-qtgraphs", pacman = "qt6-graphs" },
		},
	},
	tags = { "qt", "qt6", "c++", "library", "charts", "visualization" },
	sources = {
		{
			url = "https://download.qt.io/official_releases/qt/"
				.. version:match("^%d+%.%d+")
				.. "/"
				.. version
				.. "/submodules/qtgraphs-everywhere-src-"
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
					"zoi:@main/kde/qt6/quick3d:dev",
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
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/declarative",
					"zoi:@main/kde/qt6/quick3d",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/graphs",
					"zoi:@main/kde/qt6/quick3d:dev",
				},
			},
		},
	},
})

local src = "qtgraphs-everywhere-src-" .. version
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
	local dir = sub == "main" and "qt6-graphs" or ("qt6-graphs-" .. sub)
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
			test -e "$ROOT/usr/lib/libQt6Graphs.so.6"
			readelf -d "$ROOT/usr/lib/libQt6Graphs.so.6" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/qml/QtGraphs/qmldir"
			test ! -e "$ROOT/usr/include/qt6"
		]],
		dev = [[
			test -f "$ROOT/usr/include/qt6/QtGraphs/QGraphsTheme"
			test -f "$ROOT/usr/lib/cmake/Qt6Graphs/Qt6GraphsConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion Qt6Graphs)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
