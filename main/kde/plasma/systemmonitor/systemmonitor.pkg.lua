local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"643a5f4b9d9d008b226c2741b79e13dd441d26a6cb8bdfad76f9b9bee4ce24ab77d4e37b67da70e8442099d7231a0e6db5c07a083ec5a49bec0403aac540dca8"
-- Plasma's release managers, as Arch Linux lists them. Arch Linux also
-- lists David Edmundson's key (its user IDs are bound with SHA-1) and Marco
-- Martin's (DSA-1024), which Zoi does not accept.
local signing_keys = {
	"E0A3EB202F8E57528E13E72FD7574483BB57B18D", -- Jonathan Esk-Riddell
	"58743C0A93487794BC44ECE873C3D7758E7A544A", -- Bhushan Shah
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-3-Clause",
	"CC0-1.0",
	"GPL-2.0-only",
	"GPL-3.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-3.0-only",
	"LGPL-3.0-or-later",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- System Monitor, as Arch Linux builds it: the application, its page and
-- table QML modules and libraries, and the default pages, over
-- ksystemstats' sensors and libksysguard's process list. Upstream's tests
-- are QML tests that need a display, so the staged files are checked.

metadata({
	name = "systemmonitor",
	repo = "main/kde/plasma",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "An interface for monitoring system sensors, process information and other system resources",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/plasma-systemmonitor",
	license = "BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-3.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-3.0-only AND LGPL-3.0-or-later AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = { "plasma-systemmonitor" },
	replaces = { "@main/kde/plasma-systemmonitor<=6.8.4" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "plasma-systemmonitor", pacman = "plasma-systemmonitor" },
	},
	tags = { "kde", "plasma", "monitoring", "system", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/plasma-systemmonitor-"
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
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdeclarative:dev",
					"zoi:@main/kde/kglobalaccel:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami-addons:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/knewstuff:dev",
					"zoi:@main/kde/kpackage:dev",
					"zoi:@main/kde/kquickcharts:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/libksysguard:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/python",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/kdeclarative",
			"zoi:@main/kde/kglobalaccel",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kiconthemes",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kirigami-addons",
			"zoi:@main/kde/kitemmodels",
			"zoi:@main/kde/knewstuff",
			"zoi:@main/kde/kpackage",
			"zoi:@main/kde/kquickcharts",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/ksystemstats",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/libksysguard",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/kde/qt6/declarative",
		},
	},
})

local src = "plasma-systemmonitor-" .. version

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
		test -x "$ROOT/usr/bin/plasma-systemmonitor"
		readelf -d "$ROOT/usr/lib/libPlasmaSystemMonitorPage.so" | grep -q "libQt6Quick\.so"
		test -e "$ROOT/usr/lib/libPlasmaSystemMonitorPage.so"
		test -f "$ROOT/usr/lib/qt6/qml/org/kde/ksysguard/page/qmldir"
		test -f "$ROOT/usr/share/applications/org.kde.plasma-systemmonitor.desktop"
	]])
	return true
end
