local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"c82331d4952f114be60c7bc92987f4db1d9e51d541fc37be52dad85d75b076bed2372650668b0c07028d9d18d456199c15a1f0dd8ee528db17603aa8e89b6954"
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
	"GFDL-1.2-or-later",
	"GPL-2.0-or-later",
	"LGPL-2.0-or-later",
	"MIT",
}

-- The import wizard that moves mail, settings and address books from other mail
-- clients into KMail, and its plugin library, as Arch Linux builds it.
-- Upstream's tests are not built: upstream ships none (Alpine Linux runs none
-- either); test() checks the staged files.
--   main: the library, programs, plugins and data
--   dev:  headers, .so links and the CMake package

metadata({
	name = "import-wizard",
	repo = "main/kde/akonadi",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Import data from other mail clients to KMail",
	long_description = [[
This wizard brings the data of other mail programs, such as Thunderbird and Evolution, to KMail.

- Finds the mail programs that were used on this computer
- Imports messages, filters, settings and address books, as far as the other program has them
- Lets each part be chosen
]],
	screenshots = {
		{ url = "https://invent.kde.org/pim/akonadi-import-wizard/-/raw/v" .. version .. "/doc/import-selection.png", caption = "Choosing what to import" },
	},
	categories = { "office", "internet" },
	website = "https://kontact.kde.org",
	git = "https://invent.kde.org/pim/akonadi-import-wizard",
	license = "BSD-3-Clause AND CC0-1.0 AND GFDL-1.2-or-later AND GPL-2.0-or-later AND LGPL-2.0-or-later AND MIT",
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
		main = { "akonadiimportwizard" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libKPim6ImportWizard.so",
		},
		dev = {},
	},
	replaces = { "@main/kde/akonadi-import-wizard<=26.12.0" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libKPim6ImportWizard.so.6" },
			hints = { dnf = "akonadi-import-wizard", pacman = "akonadi-import-wizard" },
		},
	},
	tags = { "kde", "qt6", "pim", "email", "import", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/akonadi-import-wizard-"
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
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kidentitymanagement:dev",
					"zoi:@main/kde/kmailtransport:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/mailcommon:dev",
					"zoi:@main/kde/mailimporter:dev",
					"zoi:@main/kde/messagelib:dev",
					"zoi:@main/kde/pimcommon:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/tools:dev",
					"zoi:@main/kde/qtkeychain-qt6:dev",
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
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kconfigwidgets",
					"zoi:@main/kde/kcontacts",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kcrash",
					"zoi:@main/kde/kdbusaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kiconthemes",
					"zoi:@main/kde/kidentitymanagement",
					"zoi:@main/kde/kmailtransport",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kxmlgui",
					"zoi:@main/kde/mailcommon",
					"zoi:@main/kde/mailimporter",
					"zoi:@main/kde/messagelib",
					"zoi:@main/kde/pimcommon",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qtkeychain-qt6",
				},
				optional = {
					"zoi:@main/kde/kdepim-addons: additional import plugins",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/akonadi/import-wizard",
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kidentitymanagement:dev",
					"zoi:@main/kde/kmailtransport:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/mailcommon:dev",
					"zoi:@main/kde/mailimporter:dev",
					"zoi:@main/kde/messagelib:dev",
					"zoi:@main/kde/pimcommon:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qtkeychain-qt6:dev",
				},
			},
		},
	},
})

local src = "akonadi-import-wizard-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKPim6ImportWizard.so",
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
			test -e "$ROOT/usr/lib/libKPim6ImportWizard.so.6"
			readelf -d "$ROOT/usr/lib/libKPim6ImportWizard.so.6" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/akonadiimportwizard"
			test -f "$ROOT/usr/lib/qt6/plugins/pim6/importwizard/balsaimporterplugin.so"
			test -f "$ROOT/usr/share/applications/org.kde.akonadiimportwizard.desktop"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKPim6ImportWizard.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KPim6/ImportWizard/importwizard/abstractaddressbook.h"
			test -f "$ROOT/usr/lib/cmake/KPim6ImportWizard/KPim6ImportWizardConfig.cmake"
			test -L "$ROOT/usr/lib/libKPim6ImportWizard.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
