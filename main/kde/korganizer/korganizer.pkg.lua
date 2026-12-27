local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; its SHA256 matches KDE's .sha256 file and Arch Linux,
-- and the release is checked against its signature, made with a key Arch Linux
-- lists. Fedora's sources file has the first 26.12.0, which KDE replaced on
-- 10 December 2026.
local sha512 =
	"6721ad4aa7bdf7ac3704253db051322b8d50e61fe4314fd86e6642b2ae117646a5b88c8d95aa61fde9e61542dc008e21131a7182dde6d3c606acc9b64653ffe0"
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
	"CC-BY-3.0",
	"CC0-1.0",
	"GPL-2.0-or-later",
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-LGPL",
	"LicenseRef-Qt-Commercial-exception-1.0",
	"MIT",
}

-- KOrganizer, KDE's calendar and scheduling application, as Arch Linux builds
-- it. Upstream's tests run in test() (Arch Linux does not run them).

metadata({
	name = "korganizer",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Calendar and scheduling Program",
	website = "https://apps.kde.org/korganizer/",
	git = "https://invent.kde.org/pim/korganizer",
	license = "BSD-3-Clause AND CC-BY-3.0 AND CC0-1.0 AND GPL-2.0-or-later AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-LGPL AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = {
		"korganizer",
	},
	provides = {
		"libkorganizer_core.so",
		"libkorganizer_interfaces.so",
		"libkorganizerprivate.so",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libkorganizer_core.so.6" },
		hints = { dnf = "korganizer", pacman = "korganizer" },
	},
	tags = { "kde", "qt6", "pim", "calendar", "application" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/korganizer-"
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
					"zoi:@main/kde/akonadi-calendar:dev",
					"zoi:@main/kde/akonadi/contacts:dev",
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/calendarsupport:dev",
					"zoi:@main/kde/eventviews:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/incidenceeditor:dev",
					"zoi:@main/kde/kcalendarcore:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/kholidays:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/kmailtransport:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/kontactinterface:dev",
					"zoi:@main/kde/kparts:dev",
					"zoi:@main/kde/ktextaddons:dev",
					"zoi:@main/kde/kuserfeedback:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libkdepim:dev",
					"zoi:@main/kde/pimcommon:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/akonadi",
			"zoi:@main/kde/akonadi-calendar",
			"zoi:@main/kde/akonadi/contacts",
			"zoi:@main/kde/calendarsupport",
			"zoi:@main/kde/eventviews",
			"zoi:@main/kde/incidenceeditor",
			"zoi:@main/kde/kcalendarcore",
			"zoi:@main/kde/kcmutils",
			"zoi:@main/kde/kcolorscheme",
			"zoi:@main/kde/kcompletion",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcontacts",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdepim-runtime",
			"zoi:@main/kde/kholidays",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kiconthemes",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kitemmodels",
			"zoi:@main/kde/kitemviews",
			"zoi:@main/kde/kjobwidgets",
			"zoi:@main/kde/kmailtransport",
			"zoi:@main/kde/kmime",
			"zoi:@main/kde/kontactinterface",
			"zoi:@main/kde/kparts",
			"zoi:@main/kde/ktextaddons",
			"zoi:@main/kde/kuserfeedback",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/libkdepim",
			"zoi:@main/kde/pimcommon",
			"zoi:@main/kde/qt6/base",
		},
		optional = {
			"zoi:@main/kde/kdepim-addons: additional plugins",
		},
	},
	test = {
		required = {
			"zoi:@core/dbus",
		},
	},
})

local src = "korganizer-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DBUILD_TESTING=ON" })
		cmake.build("build")
	end)
end

function package(args)
	cmake.install("build")

	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			# Upstream's tests, as Alpine Linux runs them, on a private session
			# bus, on Qt's offscreen platform with a private home and runtime
			# directory.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			rm -rf "$HOME" "$XDG_RUNTIME_DIR" && mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			# The Akonadi tests against a private MariaDB or PostgreSQL server
			# are left out (those servers are not build dependencies).
			dbus-run-session -- ctest --test-dir build --output-on-failure --timeout 120 -j"$(nproc)" -E 'reparentingmodel|akonadi-(mysql|sqlite)-koeventpopupmenutest|akonadi-(mysql|pgsql)-'
			# The staged files.
			test -e "$ROOT/usr/lib/libkorganizer_core.so.6"
			test -e "$ROOT/usr/lib/libkorganizer_interfaces.so.6"
			test -e "$ROOT/usr/lib/libkorganizerprivate.so.6"
			readelf -d "$ROOT/usr/lib/libkorganizer_core.so.6" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/korganizer"
			test -f "$ROOT/usr/lib/qt6/plugins/korganizerpart.so"
			test -f "$ROOT/usr/lib/qt6/plugins/pim6/kcms/korganizer/korganizer_configcolorsandfonts.so"
			test -f "$ROOT/usr/lib/qt6/plugins/pim6/kcms/summary/kcmapptsummary.so"
			test -f "$ROOT/usr/share/applications/korganizer-import.desktop"
			test -f "$ROOT/usr/share/applications/korganizer-view.desktop"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
