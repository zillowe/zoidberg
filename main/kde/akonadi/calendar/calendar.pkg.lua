local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"33806d8e56a2362020c13b31b42ad8cf13631b183c778a5515472f65c4b468c157fe00306701bdaaf5ad667e2b84a21d472f37dcc00144b31bd8dc6d7d766d3f"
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
	"LGPL-2.0-or-later",
	"LGPL-2.1-or-later",
	"MIT",
}

-- Akonadi's calendar support (and the kalendarac reminder daemon), with the
-- Python bindings (PySide6), as Arch Linux builds it. Upstream's tests are
-- not built: Alpine Linux runs none either; test() checks the staged files.
--   main: the libraries, programs, plugins, data and the Python module
--   dev:  headers, .so links, CMake packages, and the bindings' header and
--         typesystem (for bindings that build on them)

metadata({
	name = "calendar",
	repo = "main/kde/akonadi",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Akonadi calendar integration",
	website = "https://kontact.kde.org",
	git = "https://invent.kde.org/pim/akonadi-calendar",
	license = "BSD-3-Clause AND CC0-1.0 AND LGPL-2.0-or-later AND LGPL-2.1-or-later AND MIT",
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
		main = { "kalendarac" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libKPim6AkonadiCalendar.so",
			"libKPim6AkonadiCalendarCore.so",
		},
		dev = {},
	},
	replaces = { "@main/kde/akonadi-calendar<=26.12.0" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libKPim6AkonadiCalendarCore.so.6.9" },
			hints = { dnf = "akonadi-calendar", pacman = "akonadi-calendar" },
		},
	},
	tags = { "kde", "qt6", "pim", "akonadi", "calendar", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/akonadi-calendar-"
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
					-- The Python bindings.
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/setuptools",
					"zoi:@main/gpgmepp:dev",
					"zoi:@main/kde/akonadi/contacts:dev",
					"zoi:@main/kde/akonadi/mime:dev",
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcalendarcore:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kidentitymanagement:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kmailtransport:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libkleo:dev",
					"zoi:@main/kde/messagelib:dev",
					"zoi:@main/kde/pyside6:dev",
					"zoi:@main/kde/qgpgme:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/tools:dev",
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
					"zoi:@main/gpgmepp",
					"zoi:@main/kde/akonadi",
					"zoi:@main/kde/akonadi/contacts",
					"zoi:@main/kde/akonadi/mime",
					"zoi:@main/kde/kcalendarcore",
					"zoi:@main/kde/kcodecs",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcontacts",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kcrash",
					"zoi:@main/kde/kdbusaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kidentitymanagement",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kitemmodels",
					"zoi:@main/kde/kmailtransport",
					"zoi:@main/kde/kmime",
					"zoi:@main/kde/knotifications",
					"zoi:@main/kde/kservice",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kxmlgui",
					"zoi:@main/kde/libkleo",
					"zoi:@main/kde/messagelib",
					"zoi:@main/kde/qgpgme",
					"zoi:@main/kde/qt6/base",
				},
				optional = {
					"zoi:@main/kde/pyside6: Python bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/gpgmepp:dev",
					"zoi:@main/kde/akonadi/calendar",
					"zoi:@main/kde/akonadi/contacts:dev",
					"zoi:@main/kde/akonadi/mime:dev",
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/kcalendarcore:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kidentitymanagement:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kmailtransport:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libkleo:dev",
					"zoi:@main/kde/messagelib:dev",
					"zoi:@main/kde/qgpgme:dev",
					"zoi:@main/kde/qt6/base:dev",
				},
			},
		},
	},
})

local src = "akonadi-calendar-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKPim6AkonadiCalendar.so",
	"usr/lib/libKPim6AkonadiCalendarCore.so",
	"usr/share/PySide6",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=OFF",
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
			test -e "$ROOT/usr/lib/libKPim6AkonadiCalendar.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6AkonadiCalendarCore.so.6.9"
			readelf -d "$ROOT/usr/lib/libKPim6AkonadiCalendarCore.so.6.9" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/kalendarac"
			test -f "$ROOT/usr/lib/qt6/plugins/akonadi_serializer_kcalcore.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/org.kde.kcalendarcore.calendars/libakonadicalendarplugin.so"
			# The Python module.
			py="$(ls "$ROOT"/usr/lib/python3*/site-packages/AkonadiCalendar.*.so)"
			readelf -d "$py" | grep -q 'libKPim6AkonadiCalendar\.so\.6'
			readelf -d "$py" | grep -q 'libpyside6\.abi3\.so'
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKPim6AkonadiCalendar.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KPim6/AkonadiCalendar/akonadi/calendarbase.h"
			test -f "$ROOT/usr/lib/cmake/KPim6AkonadiCalendar/KPim6AkonadiCalendarConfig.cmake"
			test -f "$ROOT/usr/lib/cmake/KPim6AkonadiCalendarCore/KPim6AkonadiCalendarCoreConfig.cmake"
			test -L "$ROOT/usr/lib/libKPim6AkonadiCalendar.so"
			test -L "$ROOT/usr/lib/libKPim6AkonadiCalendarCore.so"
			test -f "$ROOT/usr/include/PySide6/AkonadiCalendar/akonadicalendar_python.h"
			test -f "$ROOT/usr/share/PySide6/typesystems/typesystem_akonadi_calendar.xml"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
