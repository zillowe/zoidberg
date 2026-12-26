local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file and
-- Gentoo's Manifest (SHA512), and the release is checked against its
-- signature, made with a key Arch Linux lists.
local sha512 =
	"a6820e2155235a83c833a6ccbc9640047082d0097e8f65cf924871239016983f42181da8667f2c787c5b2952dfcceff321cc7bf95a8627b42f5c45e0794e646a"
-- Plasma's release managers, as Arch Linux lists them. Arch Linux also
-- lists David Edmundson's key (its user IDs are bound with SHA-1) and Marco
-- Martin's (DSA-1024), which Zoi does not accept.
local signing_keys = {
	"E0A3EB202F8E57528E13E72FD7574483BB57B18D", -- Jonathan Esk-Riddell
	"58743C0A93487794BC44ECE873C3D7758E7A544A", -- Bhushan Shah
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"CC-BY-SA-4.0",
	"CC0-1.0",
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
	"MIT",
}

-- Plasma Bigscreen, the Plasma shell for TVs, as Arch Linux builds it: the
-- Wayland session (plasma-bigscreen-wayland, on KWin), the shell and its
-- containments on Plasma Nano (@main/kde/plasma/nano), the settings
-- application and modules, the web app viewer (Qt WebEngine), the input
-- handler for TV remotes over HDMI-CEC (@main/libcec) and game controllers
-- (SDL3), with the uinput udev rule giving the seat's user access
-- (systemd-logind uaccess), and the KDE Connect integration
-- (@main/kde/kdeconnect, whose QML module the build looks up). Its tests
-- are not built, as Arch Linux; the staged files are checked.

metadata({
	name = "bigscreen",
	repo = "main/kde/plasma",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Plasma shell for TVs",
	website = "https://plasma-bigscreen.org/",
	git = "https://invent.kde.org/plasma/plasma-bigscreen",
	license = "CC-BY-SA-4.0 AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL AND MIT",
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
		"plasma-bigscreen-wayland",
		"plasma-bigscreen-envmanager",
		"plasma-bigscreen-settings",
		"plasma-bigscreen-webapp",
		"plasma-bigscreen-inputhandler",
	},
	replaces = { "@main/kde/plasma-bigscreen<=6.8.4" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "plasma-bigscreen", pacman = "plasma-bigscreen" },
	},
	tags = { "kde", "plasma", "shell", "tv", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/plasma-bigscreen-"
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
					"zoi:@core/sdl3:dev",
					"zoi:@core/systemd",
					"zoi:@core/wayland",
					"zoi:@main/kde/bluez-qt:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdeconnect",
					"zoi:@main/kde/kglobalaccel:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/ksvg:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/libkscreen:dev",
					"zoi:@main/kde/libplasma:dev",
					"zoi:@main/kde/plasma/activities-stats:dev",
					"zoi:@main/kde/plasma/activities:dev",
					"zoi:@main/kde/plasma/wayland-protocols",
					"zoi:@main/kde/plasma/workspace:dev",
					"zoi:@main/kde/qcoro:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/multimedia:dev",
					"zoi:@main/kde/qt6/tools:dev",
					"zoi:@main/kde/qt6/wayland:dev",
					"zoi:@main/kde/qt6/webengine:dev",
					"zoi:@main/libcec:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/sdl3",
			"zoi:@main/kde/bluez-qt",
			"zoi:@main/kde/kcmutils",
			"zoi:@main/kde/kcolorscheme",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/kdeclarative",
			"zoi:@main/kde/kdeconnect",
			"zoi:@main/kde/kglobalaccel",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kiconthemes",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kirigami-addons",
			"zoi:@main/kde/kitemmodels",
			"zoi:@main/kde/kjobwidgets",
			"zoi:@main/kde/knotifications",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/ksvg",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/layer-shell-qt",
			"zoi:@main/kde/libkscreen",
			"zoi:@main/kde/libplasma",
			"zoi:@main/kde/milou",
			"zoi:@main/kde/plasma/activities",
			"zoi:@main/kde/plasma/nano",
			"zoi:@main/kde/plasma/nm",
			"zoi:@main/kde/plasma/pa",
			"zoi:@main/kde/plasma/workspace",
			"zoi:@main/kde/plasma5support",
			"zoi:@main/kde/powerdevil",
			"zoi:@main/kde/qcoro",
			"zoi:@main/kde/qt6/5compat",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/kde/qt6/declarative",
			"zoi:@main/kde/qt6/multimedia",
			"zoi:@main/kde/qt6/webengine",
			"zoi:@main/kde/solid",
			"zoi:@main/libcec",
		},
	},
})

local src = "plasma-bigscreen-" .. version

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
	-- The staged session, programs and rules, and what the input handler
	-- links (HDMI-CEC and game controllers).
	sh.run([[
		test -f "$ROOT/usr/share/wayland-sessions/plasma-bigscreen-wayland.desktop"
		test -x "$ROOT/usr/bin/plasma-bigscreen-wayland"
		test -x "$ROOT/usr/bin/plasma-bigscreen-settings"
		test -x "$ROOT/usr/bin/plasma-bigscreen-webapp"
		test -x "$ROOT/usr/bin/plasma-bigscreen-envmanager"
		readelf -d "$ROOT/usr/bin/plasma-bigscreen-inputhandler" | grep -q 'libcec\.so'
		readelf -d "$ROOT/usr/bin/plasma-bigscreen-inputhandler" | grep -q 'libSDL3\.so'
		test -f "$ROOT/usr/lib/udev/rules.d/40-uinput.rules"
	]])
	return true
end
