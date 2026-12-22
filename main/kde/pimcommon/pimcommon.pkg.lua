local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"3d8a55c554066c3bd5213492efb0bfc4c9f51329dfa7d509e33c5850fd94cbd4b6606352fc82524c25428475e20813f76c34caf2669f69d470c9dac0df8b8111"
-- KDE Gear's release managers (listed by Arch Linux), the copies
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-3-Clause",
	"CC0-1.0",
	"GPL-2.0-or-later",
	"LGPL-2.0-or-later",
	"MIT",
}

-- Common widgets and Akonadi helpers of KDE PIM (with Plasma Activities
-- support), as Arch Linux builds it. Upstream's tests run in test() (Arch Linux
-- does not run them).
--   main: the libraries, plugins and data
--   dev:  headers, .so links and CMake packages

metadata({
	name = "pimcommon",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Common libraries for KDE PIM",
	website = "https://kontact.kde.org",
	git = "https://invent.kde.org/pim/pimcommon",
	license = "BSD-3-Clause AND CC0-1.0 AND GPL-2.0-or-later AND LGPL-2.0-or-later AND MIT",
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
			"libKPim6PimCommon.so",
			"libKPim6PimCommonActivities.so",
			"libKPim6PimCommonAkonadi.so",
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
			libs = { "libKPim6PimCommon.so.6.9" },
			hints = { dnf = "pimcommon", pacman = "pimcommon" },
		},
	},
	tags = { "kde", "qt6", "pim", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/pimcommon-"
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
					"zoi:@main/kde/akonadi-contacts:dev",
					"zoi:@main/kde/akonadi-search:dev",
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kimap:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kldap:dev",
					"zoi:@main/kde/knewstuff:dev",
					"zoi:@main/kde/ktextaddons:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libkdepim:dev",
					"zoi:@main/kde/plasma-activities:dev",
					"zoi:@main/kde/purpose:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-tools:dev",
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
					"zoi:@main/kde/akonadi",
					"zoi:@main/kde/akonadi-contacts",
					"zoi:@main/kde/akonadi-search",
					"zoi:@main/kde/kcmutils",
					"zoi:@main/kde/kcodecs",
					"zoi:@main/kde/kcolorscheme",
					"zoi:@main/kde/kcompletion",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcontacts",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kimap",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kitemmodels",
					"zoi:@main/kde/kldap",
					"zoi:@main/kde/knewstuff",
					"zoi:@main/kde/ktextaddons",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kxmlgui",
					"zoi:@main/kde/libkdepim",
					"zoi:@main/kde/plasma-activities",
					"zoi:@main/kde/purpose",
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/akonadi-contacts:dev",
					"zoi:@main/kde/akonadi-search:dev",
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kimap:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kldap:dev",
					"zoi:@main/kde/knewstuff:dev",
					"zoi:@main/kde/ktextaddons:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libkdepim:dev",
					"zoi:@main/kde/pimcommon",
					"zoi:@main/kde/plasma-activities:dev",
					"zoi:@main/kde/purpose:dev",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "pimcommon-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKPim6PimCommon.so",
	"usr/lib/libKPim6PimCommonActivities.so",
	"usr/lib/libKPim6PimCommonAkonadi.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DBUILD_TESTING=ON" })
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
			# Upstream's tests, as Alpine Linux runs them, without
			# needupdateversionwidgettest, on Qt's offscreen platform with a
			# private home and runtime directory.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			rm -rf "$HOME" "$XDG_RUNTIME_DIR" && mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			# The Akonadi tests against a private MariaDB or PostgreSQL server
			# are left out (those servers are not build dependencies).
			ctest --test-dir build --output-on-failure -j"$(nproc)" -E 'pimcommon-needupdateversion-needupdateversionwidgettest|akonadi-(mysql|pgsql)-'
			# The staged files.
			test -e "$ROOT/usr/lib/libKPim6PimCommon.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6PimCommonActivities.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6PimCommonAkonadi.so.6.9"
			readelf -d "$ROOT/usr/lib/libKPim6PimCommon.so.6.9" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/plugins/designer/pimcommon6akonadiwidgets.so"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKPim6PimCommon.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KPim6/PimCommon/pimcommon/abstractgenericplugin.h"
			test -f "$ROOT/usr/lib/cmake/KPim6PimCommon/KPim6PimCommonConfig.cmake"
			test -f "$ROOT/usr/lib/cmake/KPim6PimCommonActivities/KPim6PimCommonActivitiesConfig.cmake"
			test -f "$ROOT/usr/lib/cmake/KPim6PimCommonAkonadi/KPim6PimCommonAkonadiConfig.cmake"
			test -L "$ROOT/usr/lib/libKPim6PimCommon.so"
			test -L "$ROOT/usr/lib/libKPim6PimCommonActivities.so"
			test -L "$ROOT/usr/lib/libKPim6PimCommonAkonadi.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
