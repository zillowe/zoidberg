local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"b04ae90e0bf07c40d7e920a0bd79d6604d1d82515b89f9d5984e2826397d0995a6247975473932d87334e3d1547fe5290c9b39f1f70029bd703b8fa5717d5a44"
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
	"GPL-3.0-only",
	"GPL-3.0-or-later",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- BlueDevil, Plasma's Bluetooth integration, as Arch Linux builds it: the
-- kded module (agent, pairing), the Bluetooth applet and settings module,
-- the bluetooth and obexftp KIO workers, the pairing wizard and
-- bluedevil-sendfile. Its tests are not built, as Arch Linux; the staged
-- files are checked.

metadata({
	name = "bluedevil",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Integrate the Bluetooth technology within KDE workspace and applications",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/bluedevil",
	license = "BSD-2-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND GPL-3.0-or-later AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = { "bluedevil-sendfile", "bluedevil-wizard" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "bluedevil", pacman = "bluedevil" },
	},
	tags = { "kde", "plasma", "bluetooth", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/bluedevil-"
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
					"zoi:@main/kde/bluez-qt:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdeclarative:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/ksvg:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/libplasma:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/shared-mime-info",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/bluez-qt",
			"zoi:@main/kde/kcmutils",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/kdeclarative",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kjobwidgets",
			"zoi:@main/kde/knotifications",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/ksvg",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/libplasma",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-declarative",
		},
		optional = {
			"zoi:@core/bluez: file transfer (obexd)",
		},
	},
})

local src = "bluedevil-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DKDE_INSTALL_LIBEXECDIR=lib",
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
		test -x "$ROOT/usr/bin/bluedevil-sendfile"
		test -x "$ROOT/usr/bin/bluedevil-wizard"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/kded/bluedevil.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/kio/kio_obexftp.so"
		test -f "$ROOT/usr/lib/qt6/plugins/plasma/applets/org.kde.plasma.bluetooth.so"
		test -f "$ROOT/usr/lib/qt6/plugins/plasma/kcms/systemsettings/kcm_bluetooth.so"
		readelf -d "$ROOT/usr/lib/qt6/plugins/kf6/kded/bluedevil.so" | grep -q "libKF6BluezQt\.so"
	]])
	return true
end
