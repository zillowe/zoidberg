local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"4594d16af1545b3099650b1f1b2160d0af4b6457a57fb9d4397061c0ee268d73c8588cb893c8b02d7c95c4d10a7b9c04b46dd0855ecfeeec4ecbf34132e2c439"
-- Plasma's release managers, as Arch Linux lists them. Arch Linux also
-- lists David Edmundson's key (its user IDs are bound with SHA-1) and Marco
-- Martin's (DSA-1024), which Zoi does not accept.
local signing_keys = {
	"E0A3EB202F8E57528E13E72FD7574483BB57B18D", -- Jonathan Esk-Riddell
	"58743C0A93487794BC44ECE873C3D7758E7A544A", -- Bhushan Shah
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-2-Clause",
	"CC0-1.0",
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
}

-- Plasma's development tools, as Arch Linux builds them: plasmoidviewer,
-- plasmaengineexplorer, plasmathemeexplorer, lookandfeelexplorer,
-- iconexplorer (with its KTextEditor plugin) and kqml, with their
-- manual pages. Its tests are not built, as Arch Linux; the staged
-- files are checked.

metadata({
	name = "sdk",
	repo = "main/kde/plasma",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Applications useful for Plasma development",
	title = "Plasma SDK",
	long_description = "Programs for making widgets and themes for KDE Plasma: a viewer for widgets, explorers for icons, themes and looks, and tools for the command line.",
	categories = { "develop" },
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/plasma-sdk",
	license = "BSD-2-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND LGPL-2.0-only AND LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = { "iconexplorer", "kqml", "lookandfeelexplorer", "plasmaengineexplorer", "plasmathemeexplorer", "plasmoidviewer" },
	replaces = { "@main/kde/plasma-sdk<=6.8.4" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "plasma-sdk", pacman = "plasma-sdk" },
	},
	tags = { "kde", "plasma", "development", "sdk" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/plasma-sdk-"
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
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdeclarative:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/knewstuff:dev",
					"zoi:@main/kde/kpackage:dev",
					"zoi:@main/kde/ksvg:dev",
					"zoi:@main/kde/ktexteditor:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/libplasma:dev",
					"zoi:@main/kde/plasma5support:dev",
					"zoi:@main/kde/qt6/5compat:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/svg:dev",
					"zoi:@main/kde/qt6/tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/karchive",
			"zoi:@main/kde/kcmutils",
			"zoi:@main/kde/kcolorscheme",
			"zoi:@main/kde/kcompletion",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/kdeclarative",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kiconthemes",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kitemmodels",
			"zoi:@main/kde/knewstuff",
			"zoi:@main/kde/kpackage",
			"zoi:@main/kde/ksvg",
			"zoi:@main/kde/ktexteditor",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/libplasma",
			"zoi:@main/kde/plasma5support",
			"zoi:@main/kde/qt6/5compat",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/kde/qt6/declarative",
			"zoi:@main/kde/qt6/svg",
		},
	},
})

local src = "plasma-sdk-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=OFF",
		})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test()
	-- The staged files, and what the programs link.
	sh.run([[
		for b in iconexplorer kqml lookandfeelexplorer plasmaengineexplorer plasmathemeexplorer plasmoidviewer; do test -x "$ROOT/usr/bin/$b"; done
		readelf -d "$ROOT/usr/bin/plasmoidviewer" | grep -q "libPlasmaQuick\.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/ktexteditor/iconexplorerplugin.so"
		test -f "$ROOT/usr/share/man/man1/plasmoidviewer.1"
	]])
	return true
end
