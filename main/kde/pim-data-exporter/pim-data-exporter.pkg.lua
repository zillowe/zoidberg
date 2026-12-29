local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"9ce251a38df1f09d90760208c8f2af8af2c037e05310769a9baa416e653110841cc5e6af823f8a79ee58760421503e2c7f5daf196aea850306d1275d21ad7654"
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

-- Backup and restore of KDE PIM's data and settings (pimdataexporter), as Arch
-- Linux builds it. Upstream's tests are not built: Arch Linux does not build
-- them (Alpine Linux does not package it); test() checks the staged files.

metadata({
	name = "pim-data-exporter",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Import and export KDE PIM settings",
	long_description = [[
PIM Data Exporter saves the data of KDE's mail, calendar and contact programs in one file, and brings it back on this or another computer.

It covers messages, contacts, calendars, filters and the settings of the programs, and lets each part be chosen.
]],
	website = "https://apps.kde.org/pimdataexporter/",
	git = "https://invent.kde.org/pim/pim-data-exporter",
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
	bins = {
		"pimdataexporter",
		"pimdataexporterconsole",
	},
	provides = {
		"libpimdataexporterprivate.so",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libpimdataexporterprivate.so.6" },
		hints = { dnf = "pim-data-exporter", pacman = "pim-data-exporter" },
	},
	tags = { "kde", "qt6", "pim", "backup", "application" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/pim-data-exporter-"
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
					"zoi:@main/kde/akonadi/mime:dev",
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kcalendarcore:dev",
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
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/kmailtransport:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/kstatusnotifieritem:dev",
					"zoi:@main/kde/ktextaddons:dev",
					"zoi:@main/kde/kuserfeedback:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/mailcommon:dev",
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
			"zoi:@main/kde/akonadi/mime",
			"zoi:@main/kde/karchive",
			"zoi:@main/kde/kcalendarcore",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcontacts",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kiconthemes",
			"zoi:@main/kde/kidentitymanagement",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kitemviews",
			"zoi:@main/kde/kmailtransport",
			"zoi:@main/kde/kmime",
			"zoi:@main/kde/kstatusnotifieritem",
			"zoi:@main/kde/ktextaddons",
			"zoi:@main/kde/kuserfeedback",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/mailcommon",
			"zoi:@main/kde/pimcommon",
			"zoi:@main/kde/qt6/base",
		},
	},
})

local src = "pim-data-exporter-" .. version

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
			test -e "$ROOT/usr/lib/libpimdataexporterprivate.so.6"
			readelf -d "$ROOT/usr/lib/libpimdataexporterprivate.so.6" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/pimdataexporter"
			test -x "$ROOT/usr/bin/pimdataexporterconsole"
			test -f "$ROOT/usr/share/applications/org.kde.pimdataexporter.desktop"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
