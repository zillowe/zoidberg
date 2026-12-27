local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"d5b7ece37d3fc549d7641ab6628b5f20d3138fb9249a5c61b4d183a2195c90b2bb0d283f56a34a4b6caa7136484ee95d89b9e5f073c2f069c229fb52f3f52779"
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
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LGPL-2.0-or-later",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-Qt-Commercial-exception-1.0",
	"MIT",
}

-- Calendar helpers shared by KOrganizer and its plugins, as Arch Linux builds
-- it. Upstream's tests run in test() (Arch Linux does not run them).
--   main: the library and data
--   dev:  headers, .so links and the CMake package

metadata({
	name = "calendarsupport",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Calendar support library",
	website = "https://kontact.kde.org",
	git = "https://invent.kde.org/pim/calendarsupport",
	license = "BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-or-later AND LicenseRef-KDE-Accepted-GPL AND MIT",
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
			"libKPim6CalendarSupport.so",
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
			libs = { "libKPim6CalendarSupport.so.6.9" },
			hints = { dnf = "calendarsupport", pacman = "calendarsupport" },
		},
	},
	tags = { "kde", "qt6", "pim", "calendar", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/calendarsupport-"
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
					-- xmllint, for testextensivedisplaystring.
					"zoi:@core/libxml2",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/akonadi-calendar:dev",
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/grantleetheme:dev",
					"zoi:@main/kde/kcalendarcore:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/kholidays:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kidentitymanagement:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/ktexttemplate:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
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
					"zoi:@main/kde/akonadi-calendar",
					"zoi:@main/kde/grantleetheme",
					"zoi:@main/kde/kcalendarcore",
					"zoi:@main/kde/kcodecs",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kguiaddons",
					"zoi:@main/kde/kholidays",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kiconthemes",
					"zoi:@main/kde/kidentitymanagement",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kmime",
					"zoi:@main/kde/kservice",
					"zoi:@main/kde/ktexttemplate",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/akonadi-calendar:dev",
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/calendarsupport",
					"zoi:@main/kde/grantleetheme:dev",
					"zoi:@main/kde/kcalendarcore:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/kholidays:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kidentitymanagement:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/ktexttemplate:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "calendarsupport-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKPim6CalendarSupport.so",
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
			# Upstream's tests, as Alpine Linux runs them, on Qt's offscreen
			# platform with a private home and runtime directory.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			rm -rf "$HOME" "$XDG_RUNTIME_DIR" && mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			# The Akonadi tests against a private MariaDB or PostgreSQL server
			# are left out (those servers are not build dependencies).
			ctest --test-dir build --output-on-failure -j"$(nproc)" -E 'akonadi-(mysql|pgsql)-'
			# The staged files.
			test -e "$ROOT/usr/lib/libKPim6CalendarSupport.so.6.9"
			readelf -d "$ROOT/usr/lib/libKPim6CalendarSupport.so.6.9" | grep -q 'libQt6Core\.so\.6'
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKPim6CalendarSupport.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KPim6/CalendarSupport/calendarsupport/archivedialog.h"
			test -f "$ROOT/usr/lib/cmake/KPim6CalendarSupport/KPim6CalendarSupportConfig.cmake"
			test -L "$ROOT/usr/lib/libKPim6CalendarSupport.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
