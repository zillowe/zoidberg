local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"f6009b6377c20fc9f6bb4f49391840dc207cafa2baa5bf8244191e1b6f0a2076ef14e0b0530c0c5d3ee78a396355490b18c5cb7f4522275d6a9a1decf1bcf647"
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
	"LGPL-2.1-or-later",
	"MIT",
	"ODbL-1.0",
}

-- Access to public transport journey and departure data (HAFAS, EFA,
-- Navitia, OpenTripPlanner, Motis and other backends), the onboard
-- (train/bus Wi-Fi) status API and their QML modules, as Arch Linux builds
-- it: with NetworkManagerQt (onboard status detection), and protobuf only
-- for building (upstream's OSM PBF reader, which nothing installed uses).
-- The Transport API Repository coverage tools (Clipper) and the OSM line
-- metadata regeneration (OsmTools) are upstream's own maintenance tools and
-- stay off, as on Arch. Used by @main/kde/kosmindoormap.
-- Upstream's tests run in test() (Arch Linux does not run them).
--   main: the libraries, the QML modules and translations
--   dev:  headers, .so links, Qt metatypes and the CMake package

metadata({
	name = "kpublictransport",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library to assist with accessing public transport timetables and other data",
	website = "https://invent.kde.org/libraries/kpublictransport",
	git = "https://invent.kde.org/libraries/kpublictransport",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND LGPL-2.0-or-later AND LGPL-2.1-or-later AND MIT AND ODbL-1.0",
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
		main = {},
		dev = {},
	},
	sub_provides = {
		main = {
			"libKPublicTransport.so",
			"libKPublicTransportOnboard.so",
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
			libs = { "libKPublicTransport.so.1" },
			hints = { dnf = "kpublictransport", pacman = "kpublictransport" },
		},
	},
	tags = { "kde", "qt6", "public-transport", "travel", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kpublictransport-"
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
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
					"zoi:@main/abseil-cpp:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kirigami-addons:dev",
					"zoi:@main/kde/kitemmodels",
					"zoi:@main/kde/networkmanager-qt:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6-location:dev",
					"zoi:@main/kde/qt6-positioning:dev",
					"zoi:@main/protobuf",
					"zoi:@main/protobuf:dev",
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
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/networkmanager-qt",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/declarative",
					"zoi:@main/kde/qt6-location",
				},
				optional = {
					"zoi:@main/kde/kirigami-addons: QML bindings",
					"zoi:@main/kde/kitemmodels: QML bindings",
					"zoi:@main/kde/qt6-positioning: QML bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kpublictransport",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
				},
			},
		},
	},
})

local src = "kpublictransport-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKPublicTransport.so",
	"usr/lib/libKPublicTransportOnboard.so",
	"usr/lib/qt6/metatypes",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=ON",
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
			# Upstream's tests (offline, on recorded backend replies), on Qt's
			# offscreen platform with a private home and runtime directory.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			rm -rf "$HOME" "$XDG_RUNTIME_DIR" && mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			ctest --test-dir build --output-on-failure -j"$(nproc)"
			# The staged files: zlib and NetworkManagerQt are linked.
			lib="$ROOT/usr/lib/libKPublicTransport.so.1"
			test -e "$lib"
			readelf -d "$lib" | grep -q 'libz\.so\.1'
			readelf -d "$ROOT/usr/lib/libKPublicTransportOnboard.so.1" | grep -q 'libKF6NetworkManagerQt\.so\.6'
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/kpublictransport/qmldir"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/kpublictransport/ui/qmldir"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/kpublictransport/onboard/qmldir"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKPublicTransport.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KPublicTransport/kpublictransport_version.h"
			test -f "$ROOT/usr/lib/cmake/KPublicTransport/KPublicTransportConfig.cmake"
			test -L "$ROOT/usr/lib/libKPublicTransport.so"
			test -L "$ROOT/usr/lib/libKPublicTransportOnboard.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
