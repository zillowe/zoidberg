local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"16f7a6bc23abea6e01a9ab5f5e70f19e268d7d37903be381371a002c45afe8b1231dbfc5958ada8c5a86a782540e204ec5c7d8569b226833a5a08e0d3661209b"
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
	"BSD-3-Clause",
	"CC0-1.0",
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"GPL-3.0-or-later",
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
	"MIT",
}

-- PowerDevil, Plasma's power management daemon, as Arch Linux builds it:
-- the daemon (a systemd user unit), its actions (screen and keyboard
-- brightness, dimming, DPMS, power buttons, power profiles, suspend), the
-- KAuth helpers (backlight, charge thresholds, discrete GPU, wakeup
-- sources), the battery and brightness applets, the KRunner plugin and
-- the settings modules, with DDC/CI monitor brightness (ddcutil) and the
-- Wayland protocols. Its tests need a session, so (as Arch Linux) they
-- are not built and the staged files are checked instead.

metadata({
	name = "powerdevil",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Manages the power consumption settings of a Plasma Shell",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/powerdevil",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND GPL-3.0-or-later AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "powerdevil", pacman = "powerdevil" },
	},
	tags = { "kde", "plasma", "power-management", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/powerdevil-"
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
					"zoi:@core/systemd:libs",
					"zoi:@core/wayland",
					"zoi:@main/ddcutil:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kauth:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/kglobalaccel:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kidletime:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kpackage:dev",
					"zoi:@main/kde/krunner:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libkscreen:dev",
					"zoi:@main/kde/libplasma:dev",
					"zoi:@main/kde/plasma-activities:dev",
					"zoi:@main/kde/plasma-wayland-protocols",
					"zoi:@main/kde/plasma-workspace:dev",
					"zoi:@main/kde/qcoro:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/solid:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/systemd:libs",
			"zoi:@core/wayland",
			"zoi:@main/ddcutil",
			"zoi:@main/kde/kauth",
			"zoi:@main/kde/kcmutils",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/kglobalaccel",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kidletime",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kitemmodels",
			"zoi:@main/kde/knotifications",
			"zoi:@main/kde/kpackage",
			"zoi:@main/kde/krunner",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/libkscreen",
			"zoi:@main/kde/libplasma",
			"zoi:@main/kde/plasma-activities",
			"zoi:@main/kde/plasma-workspace",
			"zoi:@main/kde/qcoro",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-declarative",
			"zoi:@main/kde/solid",
			-- battery, AC and lid state, over D-Bus
			"zoi:@main/upower",
		},
		optional = {
			"zoi:@main/kde/kinfocenter: the Energy Information module",
			"zoi:@main/power-profiles-daemon: power profiles support",
		},
	},
})

local src = "powerdevil-" .. version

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
		test -x "$ROOT/usr/lib/org_kde_powerdevil"
		test -e "$ROOT/usr/lib/libpowerdevilcore.so.2"
		test -x "$ROOT/usr/lib/kf6/kauth/backlighthelper"
		test -x "$ROOT/usr/lib/kf6/kauth/chargethresholdhelper"
		test -f "$ROOT/usr/lib/systemd/user/plasma-powerdevil.service"
		test -f "$ROOT/usr/lib/qt6/plugins/plasma/applets/org.kde.plasma.battery.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/krunner/krunner_powerdevil.so"
		test -f "$ROOT/usr/lib/qt6/plugins/powerdevil/action/powerdevil_dpmsaction.so"
		test -f "$ROOT/usr/share/dbus-1/system-services/org.kde.powerdevil.backlighthelper.service"
		find "$ROOT/usr/lib" -name "*.so*" -type f -exec readelf -d {} + | grep -q "libddcutil\.so"
	]])
	return true
end
