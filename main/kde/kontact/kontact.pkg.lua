local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"7f18b9fd643050c7ab8ae0ab0e01ff6868dcf201e32589d41edb2abaf06452d0f10fc6ec86699c09bb727f45b388c785ca9854e52a099cfff51d91156181c5da"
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
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"LicenseRef-Qt-Commercial-exception-1.0",
	"MIT",
}

-- Kontact, KDE's personal information manager shell for KMail, KOrganizer,
-- KAddressBook and Akregator, as Arch Linux builds it. Upstream's tests are not
-- built: upstream ships none (Alpine Linux runs none either); test() checks the
-- staged files.

metadata({
	name = "kontact",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "KDE Personal Information Manager",
	website = "https://apps.kde.org/kontact/",
	git = "https://invent.kde.org/pim/kontact",
	license = "BSD-3-Clause AND CC0-1.0 AND GFDL-1.2-or-later AND GPL-2.0-or-later AND LGPL-2.0-only AND LGPL-2.0-or-later AND MIT",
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
		"kontact",
	},
	provides = {
		"libkontactprivate.so",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libkontactprivate.so.6" },
		hints = { dnf = "kontact", pacman = "kontact" },
	},
	tags = { "kde", "qt6", "pim", "application" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kontact-"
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
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/grantleetheme:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/kontactinterface:dev",
					"zoi:@main/kde/kparts:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/ktextaddons:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libkdepim:dev",
					"zoi:@main/kde/pimcommon:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/qt6-webengine:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/grantleetheme",
			"zoi:@main/kde/kcmutils",
			"zoi:@main/kde/kcolorscheme",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kiconthemes",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kjobwidgets",
			"zoi:@main/kde/kmail-account-wizard",
			"zoi:@main/kde/kontactinterface",
			"zoi:@main/kde/kparts",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/ktextaddons",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/libkdepim",
			"zoi:@main/kde/pimcommon",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-webengine",
		},
		optional = {
			"zoi:@main/kde/akregator: the feed reader part",
			"zoi:@main/kde/kaddressbook: the contacts part",
			"zoi:@main/kde/kmail: the mail part",
			"zoi:@main/kde/korganizer: the calendar, to-do and journal parts",
		},
	},
})

local src = "kontact-" .. version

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
			test -e "$ROOT/usr/lib/libkontactprivate.so.6"
			readelf -d "$ROOT/usr/lib/libkontactprivate.so.6" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/kontact"
			test -f "$ROOT/usr/lib/qt6/plugins/pim6/kcms/kontact/kcm_kontact.so"
			test -f "$ROOT/usr/share/applications/org.kde.kontact.desktop"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
