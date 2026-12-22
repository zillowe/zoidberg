local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"2720b9e7be4dd89da11a91fdd2c054f61b37d1d92b85d8b15c8d1165d7485d500ed3e5cedb5442234bd6306529a8efad523da87c7370017e26dec6568599f96b"
-- KDE Gear's release managers (listed by Arch Linux), the copies
-- @main/kde/kitinerary uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-2-Clause",
	"BSD-3-Clause",
	"CC0-1.0",
	"LGPL-2.0-or-later",
	"LGPL-3.0-or-later",
	"MIT",
	"ODbL-1.0",
}

-- KDE's OpenStreetMap multi-floor indoor map renderer (train stations,
-- airports) with indoor routing, the map library Itinerary shows stations
-- with, as Arch Linux builds it: the libraries (KOSM, KOSMIndoorMap,
-- KOSMIndoorRouting), their QML modules (with the KPublicTransport
-- integration), opening hours from @main/kde/kopeninghours, routing on
-- @main/recastnavigation, and the stand-alone demo application
-- (kosmindoormap-app). Protobuf builds the OSM PBF reader of upstream's
-- data tools, which are not installed; the dependencies otherwise follow
-- Arch Linux's. The OsmTools line
-- metadata regeneration is upstream's maintenance tool and stays off, as
-- on Arch. Upstream's tests run in test() (Arch Linux does not run them).
--   main: the libraries, QML modules, the demo application and
--         translations
--   dev:  headers, .so links, Qt metatypes and the CMake package

metadata({
	name = "kosmindoormap",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "OSM multi-floor indoor map renderer",
	website = "https://invent.kde.org/libraries/kosmindoormap",
	git = "https://invent.kde.org/libraries/kosmindoormap",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND LGPL-2.0-or-later AND LGPL-3.0-or-later AND MIT AND ODbL-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "kosmindoormap-app" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libKOSM.so",
			"libKOSMIndoorMap.so",
			"libKOSMIndoorRouting.so",
		},
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libKOSMIndoorMap.so.1" },
			hints = { dnf = "kosmindoormap", pacman = "kosmindoormap" },
		},
	},
	tags = { "kde", "qt6", "osm", "maps", "indoor", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kosmindoormap-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bison",
					"zoi:@core/cmake",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/zlib",
					"zoi:@main/abseil-cpp:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kirigami-addons:dev",
					"zoi:@main/kde/kopeninghours:dev",
					"zoi:@main/kde/kpublictransport:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/protobuf",
					"zoi:@main/protobuf:dev",
					"zoi:@main/recastnavigation:dev",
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
					"zoi:@main/abseil-cpp",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kirigami",
					"zoi:@main/kde/kirigami-addons",
					"zoi:@main/kde/kopeninghours",
					"zoi:@main/kde/kpublictransport",
					"zoi:@main/kde/kservice",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/protobuf",
					"zoi:@main/recastnavigation",
				},
				optional = {
					"zoi:@main/kde/kcontacts: QML bindings",
					"zoi:@main/kde/qt6-declarative: QML bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kopeninghours:dev",
					"zoi:@main/kde/kosmindoormap",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "kosmindoormap-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKOSM.so",
	"usr/lib/libKOSMIndoorMap.so",
	"usr/lib/libKOSMIndoorRouting.so",
	"usr/lib/qt6/metatypes",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=ON",
			"-DBUILD_STANDALONE_APP=ON",
			"-DCMAKE_FIND_PACKAGE_PREFER_CONFIG=ON",
			"-Dprotobuf_MODULE_COMPATIBLE=ON",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			# Upstream's tests (and the demo application's QML self-test), on
			# Qt's offscreen platform with a private home and runtime
			# directory.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			rm -rf "$HOME" "$XDG_RUNTIME_DIR" && mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			ctest --test-dir build --output-on-failure -j"$(nproc)"
			# The staged files: opening hours and routing are linked.
			map="$ROOT/usr/lib/libKOSMIndoorMap.so.1"
			readelf -d "$map" | grep -q 'libKOpeningHours\.so\.1'
			readelf -d "$ROOT/usr/lib/libKOSMIndoorRouting.so.1" | grep -q 'libDetour\.so\.1'
			test -x "$ROOT/usr/bin/kosmindoormap-app"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/kosmindoormap/qmldir"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/kosmindoormap/kpublictransport/qmldir"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/kosmindoorrouting/qmldir"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKOSMIndoorMap.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/kosmindoormap_version.h"
			test -f "$ROOT/usr/lib/cmake/KOSMIndoorMap/KOSMIndoorMapConfig.cmake"
			test -L "$ROOT/usr/lib/libKOSMIndoorMap.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
