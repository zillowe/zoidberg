local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"ecc8980cac21f5d606e814eb6f7d68fd1ee866c813d2994a8111c363f19566d295099fa376d668df09d92234cdf54593cf10c836357a564d6b9e4539953f2def"
-- KDE Gear's release managers (listed by Arch Linux), the copies
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/ (the Qt LGPL exception is
-- part of the LGPL texts it applies to).
local licenses = {
	"Apache-2.0",
	"BSD-3-Clause",
	"BSL-1.0",
	"CC0-1.0",
	"GPL-3.0-only",
	"GPL-3.0-or-later",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"MIT",
	"ODbL-1.0",
	"Qt-LGPL-exception-1.1",
}

-- Marble, KDE's virtual globe and world atlas, as Arch Linux builds its
-- marble pkgbase (Qt and KDE builds, the touch-friendly Marble Maps and
-- Behaim globe, no examples) and splits it. digiKam's geolocation uses the
-- Marble widget library. Upstream's tests are not built (Arch Linux builds
-- without them); test() checks the staged files.
-- Left out: the WLAN position provider, which needs libwlocate (not
-- packaged; it locates through the OpenWLANMap service). The gpsd, APRS
-- (Qt Serial Port) and shapefile (@main/shapelib) plugins are built; their
-- libraries are optional at run time as in Arch Linux.
--   main:   the KDE application, its KPart, the KRunner plugin, and the
--           world clock and world map Plasma add-ons
--   common: the libraries (libmarblewidget-qt6, libastro), the plugins,
--           the QML modules, the Qt Designer plugins and the map data
--   dev:    headers, .so links, the CMake packages and the qmake module
--   qt:     marble-qt, the Qt-only application
--   maps:   Marble Maps, the touch-friendly map application
--   behaim: the Behaim globe

metadata({
	name = "marble",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Desktop Globe",
	website = "https://apps.kde.org/marble/",
	git = "https://invent.kde.org/education/marble",
	license = "Apache-2.0 AND BSD-3-Clause AND BSL-1.0 AND CC0-1.0 AND GPL-3.0-only AND GPL-3.0-or-later AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND MIT AND ODbL-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	sub_packages = { "main", "common", "dev", "qt", "maps", "behaim" },
	main_subs = { "main", "common" },
	sub_bins = {
		main = { "marble" },
		common = {},
		dev = {},
		qt = { "marble-qt" },
		maps = { "marble-maps" },
		behaim = { "marble-behaim" },
	},
	sub_provides = {
		main = {},
		common = {
			"libastro.so",
			"libmarblewidget-qt6.so",
		},
		dev = {},
		qt = {},
		maps = {},
		behaim = {},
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
			commands = { "marble" },
			hints = { dnf = "marble", pacman = "marble" },
		},
		common = {
			libs = { "libmarblewidget-qt6.so.28" },
			hints = { dnf = "marble-widget-qt6", pacman = "marble-common" },
		},
		qt = {
			commands = { "marble-qt" },
			hints = { dnf = "marble-qt", pacman = "marble-qt" },
		},
		maps = {
			commands = { "marble-maps" },
			hints = { pacman = "marble-maps" },
		},
		behaim = {
			commands = { "marble-behaim" },
			hints = { pacman = "marble-behaim" },
		},
	},
	tags = { "kde", "qt6", "application", "maps", "globe", "geography" },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "5h",
	},
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/marble-"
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
					"zoi:@main/gpsd:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kirigami-addons:dev",
					"zoi:@main/kde/knewstuff:dev",
					"zoi:@main/kde/kparts:dev",
					"zoi:@main/kde/krunner:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libplasma:dev",
					"zoi:@main/kde/phonon:dev",
					"zoi:@main/kde/plasma5support:dev",
					"zoi:@main/kde/qt6-5compat:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-positioning:dev",
					"zoi:@main/kde/qt6-serialport:dev",
					"zoi:@main/kde/qt6-svg:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/qt6-webchannel:dev",
					"zoi:@main/kde/qt6-webengine:dev",
					"zoi:@main/protobuf:dev",
					"zoi:@main/shapelib:dev",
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
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kconfigwidgets",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kcrash",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kparts",
					"zoi:@main/kde/krunner",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kxmlgui",
					"zoi:@main/kde/marble:common",
					"zoi:@main/kde/qt6-base",
				},
				optional = {
					"zoi:@main/kde/kcmutils: Plasma applets",
					"zoi:@main/kde/kirigami-addons: Plasma applets",
					"zoi:@main/kde/libplasma: Plasma applets",
					"zoi:@main/kde/plasma5support: Plasma applets",
				},
			},
			common = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/zlib",
					"zoi:@main/abseil-cpp",
					"zoi:@main/kde/phonon",
					"zoi:@main/kde/qt6-5compat",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
					"zoi:@main/kde/qt6-positioning",
					"zoi:@main/kde/qt6-svg",
					"zoi:@main/kde/qt6-webchannel",
					"zoi:@main/kde/qt6-webengine",
					"zoi:@main/protobuf",
				},
				optional = {
					"zoi:@main/gpsd: GPS based geolocation",
					"zoi:@main/kde/qt6-serialport: APRS plugin",
					"zoi:@main/shapelib: SHP plugin",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/marble:common",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-webengine:dev",
				},
			},
			qt = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/kde/marble:common",
					"zoi:@main/kde/qt6-base",
				},
			},
			maps = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kcrash",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kirigami",
					"zoi:@main/kde/kirigami-addons",
					"zoi:@main/kde/marble:common",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
					"zoi:@main/kde/qt6-webengine",
				},
			},
			behaim = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kcrash",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kirigami-addons",
					"zoi:@main/kde/marble:common",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
					"zoi:@main/kde/qt6-webengine",
				},
			},
		},
	},
})

local src = "marble-" .. version
-- Each split's files, as Arch Linux's package functions install them;
-- common keeps everything the others do not.
local split_files = {
	main = {
		"usr/bin/marble",
		"usr/lib/qt6/plugins/kf6",
		"usr/lib/qt6/plugins/libmarble_part.so",
		"usr/share/applications/org.kde.marble.desktop",
		"usr/share/config.kcfg",
		"usr/share/kxmlgui5",
		"usr/share/metainfo/org.kde.marble.appdata.xml",
		"usr/share/plasma",
	},
	dev = {
		"usr/include",
		"usr/lib/cmake",
		"usr/lib/libastro.so",
		"usr/lib/libmarblewidget-qt6.so",
		"usr/lib/qt6/mkspecs",
	},
	qt = {
		"usr/bin/marble-qt",
		"usr/share/applications/org.kde.marble-qt.desktop",
	},
	maps = {
		"usr/bin/marble-maps",
		"usr/share/applications/org.kde.marble.maps.desktop",
		"usr/share/icons/hicolor/scalable/apps/org.kde.marble.maps.svg",
		"usr/share/metainfo/org.kde.marble.maps.appdata.xml",
	},
	behaim = {
		"usr/bin/marble-behaim",
		"usr/share/applications/org.kde.marble.behaim.desktop",
		"usr/share/icons/hicolor/scalable/apps/org.kde.marble.behaim.svg",
		"usr/share/metainfo/org.kde.marble.behaim.appdata.xml",
	},
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=OFF",
			-- As Arch Linux.
			"-DCMAKE_INSTALL_SYSCONFDIR=/etc",
			"-DCMAKE_CXX_STANDARD=17",
			"-DQT_PLUGINS_DIR=lib/qt6/plugins",
			"-DBUILD_QT_AND_KDE=ON",
			"-DBUILD_TOUCH=ON",
			"-DBUILD_MARBLE_EXAMPLES=OFF",
			"-DMOBILE=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "common" then
		for _, s in ipairs({ "main", "dev", "qt", "maps", "behaim" }) do
			files.remove(split_files[s])
		end
	else
		files.keep(split_files[sub])
	end

	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -x "$ROOT/usr/bin/marble"
			test -f "$ROOT/usr/lib/qt6/plugins/libmarble_part.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/krunner/plasma_runner_marble.so"
			test -d "$ROOT/usr/share/plasma/plasmoids/org.kde.plasma.worldclock"
			test ! -e "$ROOT/usr/lib/libmarblewidget-qt6.so.$VER"
		]],
		common = [[
			test -e "$ROOT/usr/lib/libmarblewidget-qt6.so.28"
			test -e "$ROOT/usr/lib/libastro.so.1"
			readelf -d "$ROOT/usr/lib/libmarblewidget-qt6.so.28" | grep -q 'libQt6WebEngineWidgets'
			test -f "$ROOT/usr/lib/marble/plugins/GpsdPositionProviderPlugin.so"
			test -f "$ROOT/usr/lib/marble/plugins/ShpPlugin.so"
			test -f "$ROOT/usr/lib/marble/plugins/AprsPlugin.so"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/marble/qmldir"
			test -d "$ROOT/usr/share/marble/data/maps"
			test ! -e "$ROOT/usr/bin/marble"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libmarblewidget-qt6.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/marble/MarbleWidget.h"
			test -f "$ROOT/usr/lib/cmake/Marble/MarbleConfig.cmake"
			test -f "$ROOT/usr/lib/cmake/Astro/AstroConfig.cmake"
			test -L "$ROOT/usr/lib/libmarblewidget-qt6.so"
			test -L "$ROOT/usr/lib/libastro.so"
		]],
		qt = [[
			test -x "$ROOT/usr/bin/marble-qt"
		]],
		maps = [[
			test -x "$ROOT/usr/bin/marble-maps"
		]],
		behaim = [[
			test -x "$ROOT/usr/bin/marble-behaim"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
