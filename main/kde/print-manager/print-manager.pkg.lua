local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"4d08c9b68b7d4cb4e227fdf9d033a4d7f11d583fb0bca5852c82229815230c20149571e942ae195b14b72bde3f751e821e62fb9720e486556f92addfbc850b63"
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
	"GPL-2.0-or-later",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- Plasma's printing tools, as Arch Linux builds them: the printers
-- settings module, the print queue applet and application
-- (plasma-print-queue), configure-printer and the kded module for
-- printer notifications, over CUPS 2 (libcups). The driver auto-detection
-- comes from system-config-printer's D-Bus service
-- (@main/system-config-printer; optional, as Arch Linux has it), and (as
-- Arch Linux) its PackageKit install offer is not built. Its tests are not
-- built, as Arch Linux; the staged files are checked.

metadata({
	name = "print-manager",
	repo = "main/kde",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A tool for managing print jobs and printers",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/print-manager",
	license = "BSD-3-Clause AND GPL-2.0-or-later AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-LGPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = { "configure-printer", "plasma-print-queue" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "plasma-print-manager", pacman = "print-manager" },
	},
	tags = { "kde", "plasma", "printing", "cups", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/print-manager-"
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
					"zoi:@main/cups:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdeclarative:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami-addons:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/libplasma:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/cups:libs",
			"zoi:@main/kde/kcmutils",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/kdeclarative",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kirigami-addons",
			"zoi:@main/kde/kitemmodels",
			"zoi:@main/kde/knotifications",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/libplasma",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-declarative",
		},
		optional = {
			"zoi:@main/system-config-printer: auto-detect the printer driver",
		},
	},
})

local src = "print-manager-" .. version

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
		test -x "$ROOT/usr/bin/configure-printer"
		test -x "$ROOT/usr/bin/plasma-print-queue"
		readelf -d "$ROOT/usr/lib/libkcups.so" | grep -q "libcups\.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/kded/printmanager.so"
		test -f "$ROOT/usr/lib/qt6/plugins/plasma/kcms/systemsettings/kcm_printer_manager.so"
		test -f "$ROOT/usr/lib/qt6/plugins/plasma/applets/org.kde.plasma.printmanager.so"
	]])
	return true
end
