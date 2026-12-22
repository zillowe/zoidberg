local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"564a62a72ee3b919f36c29e6fa2a46e09f30469e41353c953d5e7526c1d4dce867066f43464f3dc3fc87a7acd9f7131809a0dcc42447e5590dddc22246b9900f"
-- KDE Gear's release managers (listed by Arch Linux), the copies
-- @main/kde/kaccounts-integration uses.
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
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"GPL-3.0-or-later",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LGPL-3.0-or-later",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
	"LicenseRef-Qt-Commercial-exception-1.0",
}

-- Merkuro, KDE's Kirigami suite for mail, calendars, contacts and tasks, as
-- Arch Linux builds it. Upstream's tests are not built: Alpine Linux does not
-- run them either; test() checks the staged files.

metadata({
	name = "merkuro",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Application suite designed to handle emails, calendars, contacts and tasks",
	website = "https://apps.kde.org/merkuro/",
	git = "https://invent.kde.org/pim/merkuro",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND GPL-3.0-or-later AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND LGPL-3.0-or-later AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL",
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
		"merkuro-calendar",
		"merkuro-contact",
		"merkuro-mail",
	},
	provides = {
		"libMerkuroComponents.so",
		"libmerkuro_contact.so",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libmerkuro_contact.so.6" },
		hints = { dnf = "merkuro", pacman = "merkuro" },
	},
	tags = { "kde", "qt6", "pim", "email", "calendar", "contacts", "application", "kirigami" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/merkuro-"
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
					"zoi:@main/gpgmepp:dev",
					"zoi:@main/kde/akonadi-calendar:dev",
					"zoi:@main/kde/akonadi-contacts:dev",
					"zoi:@main/kde/akonadi-mime:dev",
					"zoi:@main/kde/akonadi-search:dev",
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcalendarcore:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdeclarative:dev",
					"zoi:@main/kde/kholidays:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kidentitymanagement:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami-addons:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kmailtransport:dev",
					"zoi:@main/kde/kmbox:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/ksvg:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/libkdepim:dev",
					"zoi:@main/kde/libkleo:dev",
					"zoi:@main/kde/libplasma:dev",
					"zoi:@main/kde/mailcommon:dev",
					"zoi:@main/kde/messagelib:dev",
					"zoi:@main/kde/mimetreeparser:dev",
					"zoi:@main/kde/pimcommon:dev",
					"zoi:@main/kde/prison:dev",
					"zoi:@main/kde/purpose:dev",
					"zoi:@main/kde/qqc2-desktop-style:dev",
					"zoi:@main/kde/qt6-5compat:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-location:dev",
					"zoi:@main/kde/qt6-positioning:dev",
					"zoi:@main/kde/qt6-tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/gpgmepp",
			"zoi:@main/kde/akonadi",
			"zoi:@main/kde/akonadi-calendar",
			"zoi:@main/kde/akonadi-contacts",
			"zoi:@main/kde/akonadi-mime",
			"zoi:@main/kde/akonadi-search",
			"zoi:@main/kde/kcalendarcore",
			"zoi:@main/kde/kcodecs",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcontacts",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/kdeclarative",
			"zoi:@main/kde/kdepim-runtime",
			"zoi:@main/kde/kholidays",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kidentitymanagement",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kirigami-addons",
			"zoi:@main/kde/kitemmodels",
			"zoi:@main/kde/kmailtransport",
			"zoi:@main/kde/kmbox",
			"zoi:@main/kde/kmime",
			"zoi:@main/kde/knotifications",
			"zoi:@main/kde/ksvg",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/libkdepim",
			"zoi:@main/kde/libkleo",
			"zoi:@main/kde/libplasma",
			"zoi:@main/kde/mailcommon",
			"zoi:@main/kde/messagelib",
			"zoi:@main/kde/mimetreeparser",
			"zoi:@main/kde/pimcommon",
			"zoi:@main/kde/prison",
			"zoi:@main/kde/purpose",
			"zoi:@main/kde/qqc2-desktop-style",
			"zoi:@main/kde/qt6-5compat",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-declarative",
			"zoi:@main/kde/qt6-location",
			"zoi:@main/kde/qt6-positioning",
		},
	},
})

local src = "merkuro-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DBUILD_TESTING=OFF" })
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
			test -e "$ROOT/usr/lib/libMerkuroComponents.so.6"
			test -e "$ROOT/usr/lib/libmerkuro_contact.so.6"
			readelf -d "$ROOT/usr/lib/libmerkuro_contact.so.6" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/merkuro-calendar"
			test -x "$ROOT/usr/bin/merkuro-contact"
			test -x "$ROOT/usr/bin/merkuro-mail"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/merkuro/components/qmldir"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/merkuro/contact/qmldir"
			test -f "$ROOT/usr/lib/qt6/plugins/plasma/applets/org.kde.merkuro.contact.applet.so"
			test -f "$ROOT/usr/share/applications/org.kde.merkuro.calendar.desktop"
			test -f "$ROOT/usr/share/applications/org.kde.merkuro.contact.desktop"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
