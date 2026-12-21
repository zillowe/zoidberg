local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"dbff379396b7762cf63a079b791bcffdb836faadbf4854dcfdbec5063ebc7977a6d171f9d337e3f0f0ba79fd975bbf699a9e153c9da8c48edefbe85d62a545c0"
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
	"LGPL-2.0-or-later",
	"LicenseRef-Qt-Commercial-exception-1.0",
	"MIT",
}

-- KAddressBook, KDE's contact manager, and its import/export library, as Arch
-- Linux builds it. Upstream's tests are not built: upstream ships none (Alpine
-- Linux runs none either); test() checks the staged files.
--   main: the libraries, programs, plugins and data
--   dev:  headers, .so links and the CMake package

metadata({
	name = "kaddressbook",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "KDE contact manager",
	website = "https://apps.kde.org/kaddressbook/",
	git = "https://invent.kde.org/pim/kaddressbook",
	license = "BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND LGPL-2.0-or-later AND MIT",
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
		main = { "kaddressbook" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libKPim6AddressbookImportExport.so",
			"libkaddressbookprivate.so",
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
			libs = { "libKPim6AddressbookImportExport.so.6" },
			hints = { dnf = "kaddressbook", pacman = "kaddressbook" },
		},
	},
	tags = { "kde", "qt6", "pim", "contacts", "application" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kaddressbook-"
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
					"zoi:@main/kde/grantleetheme:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kldap:dev",
					"zoi:@main/kde/kontactinterface:dev",
					"zoi:@main/kde/kparts:dev",
					"zoi:@main/kde/ktextaddons:dev",
					"zoi:@main/kde/kuserfeedback:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libkdepim:dev",
					"zoi:@main/kde/pimcommon:dev",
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
					"zoi:@main/kde/grantleetheme",
					"zoi:@main/kde/kcmutils",
					"zoi:@main/kde/kcolorscheme",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kconfigwidgets",
					"zoi:@main/kde/kcontacts",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kcrash",
					"zoi:@main/kde/kdepim-runtime",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kiconthemes",
					"zoi:@main/kde/kitemmodels",
					"zoi:@main/kde/kldap",
					"zoi:@main/kde/kontactinterface",
					"zoi:@main/kde/kparts",
					"zoi:@main/kde/ktextaddons",
					"zoi:@main/kde/kuserfeedback",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kxmlgui",
					"zoi:@main/kde/libkdepim",
					"zoi:@main/kde/pimcommon",
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/akonadi-contacts:dev",
					"zoi:@main/kde/akonadi-search:dev",
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/grantleetheme:dev",
					"zoi:@main/kde/kaddressbook",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kldap:dev",
					"zoi:@main/kde/kontactinterface:dev",
					"zoi:@main/kde/kparts:dev",
					"zoi:@main/kde/ktextaddons:dev",
					"zoi:@main/kde/kuserfeedback:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libkdepim:dev",
					"zoi:@main/kde/pimcommon:dev",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "kaddressbook-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKPim6AddressbookImportExport.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DBUILD_TESTING=OFF" })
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
			test -e "$ROOT/usr/lib/libKPim6AddressbookImportExport.so.6"
			test -e "$ROOT/usr/lib/libkaddressbookprivate.so.6"
			readelf -d "$ROOT/usr/lib/libKPim6AddressbookImportExport.so.6" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/kaddressbook"
			test -f "$ROOT/usr/lib/qt6/plugins/kaddressbookpart.so"
			test -f "$ROOT/usr/lib/qt6/plugins/pim6/kcms/kaddressbook/kaddressbook_config_activities.so"
			test -f "$ROOT/usr/lib/qt6/plugins/pim6/kontact/kontact_kaddressbookplugin.so"
			test -f "$ROOT/usr/share/applications/kaddressbook-importer.desktop"
			test -f "$ROOT/usr/share/applications/kaddressbook-view.desktop"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKPim6AddressbookImportExport.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KPim6/KAddressBookImportExport/kaddressbookimportexport/contactfields.h"
			test -f "$ROOT/usr/lib/cmake/KPim6AddressbookImportExport/KPim6AddressbookImportExportConfig.cmake"
			test -L "$ROOT/usr/lib/libKPim6AddressbookImportExport.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
