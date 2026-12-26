local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"302f83dc942824f414c8c82bfd95d2390f6c3d699ed31329f4b7d754b1caa8c1b867ccc16d7fb9e8f0d460bdd03fdd7dc80fc1535a503f364f4dc7dc55f7b75b"
-- Plasma's release managers, as Arch Linux lists them. Arch Linux also
-- lists David Edmundson's key, bound with SHA-1 self-signatures, and Marco
-- Martin's DSA-1024 key, which Zoi rejects; the releases are signed by
-- the keys below.
local signing_keys = {
	"E0A3EB202F8E57528E13E72FD7574483BB57B18D", -- Jonathan Esk-Riddell
	"58743C0A93487794BC44ECE873C3D7758E7A544A", -- Bhushan Shah
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-2-Clause",
	"BSD-3-Clause",
	"CC0-1.0",
	"GFDL-1.2-or-later",
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
	"MIT",
	"Unicode-DFS-2016",
}

-- The Plasma desktop as Arch Linux builds it: the desktop and panel
-- containments, the task manager, kickoff and pager applets, the keyboard,
-- mouse, touchpad (libinput), tablet (libwacom), game controller (SDL),
-- accessibility, activities, desktop search and regional KCMs, kaccess,
-- knetattach, the emoji picker and the input method panel with its IBus
-- backend, and the OpenDesktop accounts plugin (KAccounts).
-- The SCIM input method backend is left out: Zoidberg does not have SCIM.
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.

metadata({
	name = "desktop",
	repo = "main/kde/plasma",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "KDE Plasma Desktop",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/plasma-desktop",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND GFDL-1.2-or-later AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL AND MIT AND Unicode-DFS-2016",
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
		"kaccess",
		"knetattach",
		"krunner-plugininstaller",
		"plasma-emojier",
		"solid-action-desktop-gen",
		"tastenbrett",
	},
	provides = { "libkglobalaccelmodel.so" },
	replaces = { "@main/kde/plasma-desktop<=6.8.4" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- A large build: CI's bigger runner, with more time.
	ci = {
		tags = { ["linux-amd64"] = "saas-linux-2xlarge-amd64", linux = "saas-linux-2xlarge-amd64" },
		timeout = "5h",
	},
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "kaccess" },
		hints = { dnf = "plasma-desktop", pacman = "plasma-desktop" },
	},
	tags = { "kde", "plasma", "qt", "desktop", "settings", "applets" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/plasma-desktop-"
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
					"zoi:@core/glib2:devel",
					"zoi:@core/intltool",
					"zoi:@core/libcanberra",
					"zoi:@core/libxkbcommon",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/sdl2-compat:dev",
					"zoi:@core/systemd:libs",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xkeyboard-config",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/libxkbfile:dev",
					"zoi:@core/xorg/xcb-util-keysyms:dev",
					"zoi:@main/ibus:dev",
					"zoi:@main/kde/attica:dev",
					"zoi:@main/kde/baloo:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kaccounts-integration:dev",
					"zoi:@main/kde/kauth:dev",
					"zoi:@main/kde/kbookmarks:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdeclarative:dev",
					"zoi:@main/kde/kded:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/kglobalaccel:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami-addons:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/knewstuff:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/knotifyconfig:dev",
					"zoi:@main/kde/kpackage:dev",
					"zoi:@main/kde/kpipewire:dev",
					"zoi:@main/kde/krunner:dev",
					"zoi:@main/kde/kscreenlocker:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/ksvg:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libaccounts-qt:dev",
					"zoi:@main/kde/libksysguard:dev",
					"zoi:@main/kde/libplasma:dev",
					"zoi:@main/kde/plasma/activities-stats:dev",
					"zoi:@main/kde/plasma/activities:dev",
					"zoi:@main/kde/plasma/workspace:dev",
					"zoi:@main/kde/plasma5support:dev",
					"zoi:@main/kde/polkit-qt6:dev",
					"zoi:@main/kde/qqc2-desktop-style:dev",
					"zoi:@main/kde/qt6/5compat:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/shadertools:dev",
					"zoi:@main/kde/qt6/svg:dev",
					"zoi:@main/kde/qt6/tools:dev",
					"zoi:@main/kde/signon-plugin-oauth2:dev",
					"zoi:@main/kde/solid:dev",
					"zoi:@main/kde/sonnet:dev",
					"zoi:@main/libevdev",
					"zoi:@main/libinput",
					"zoi:@main/libwacom",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/libcanberra",
			"zoi:@core/libxkbcommon",
			"zoi:@core/sdl2-compat",
			"zoi:@core/systemd:libs",
			"zoi:@core/wayland",
			"zoi:@core/xkeyboard-config",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxcb",
			"zoi:@core/xorg/libxkbfile",
			"zoi:@core/xorg/xcb-util-keysyms",
			"zoi:@main/fonts/noto-fonts-emoji",
			"zoi:@main/kde/attica",
			"zoi:@main/kde/baloo",
			"zoi:@main/kde/kauth",
			"zoi:@main/kde/kbookmarks",
			"zoi:@main/kde/kcmutils",
			"zoi:@main/kde/kcodecs",
			"zoi:@main/kde/kcompletion",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/kdeclarative",
			"zoi:@main/kde/kded",
			"zoi:@main/kde/kglobalaccel",
			"zoi:@main/kde/kguiaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kiconthemes",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kirigami-addons",
			"zoi:@main/kde/kitemmodels",
			"zoi:@main/kde/kjobwidgets",
			"zoi:@main/kde/kmenuedit",
			"zoi:@main/kde/knewstuff",
			"zoi:@main/kde/knotifications",
			"zoi:@main/kde/knotifyconfig",
			"zoi:@main/kde/kpackage",
			"zoi:@main/kde/kpipewire",
			"zoi:@main/kde/krunner",
			"zoi:@main/kde/kscreenlocker",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/ksvg",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/libksysguard",
			"zoi:@main/kde/libplasma",
			"zoi:@main/kde/plasma/activities",
			"zoi:@main/kde/plasma/activities-stats",
			"zoi:@main/kde/plasma/workspace",
			"zoi:@main/kde/plasma5support",
			"zoi:@main/kde/polkit-kde-agent",
			"zoi:@main/kde/polkit-qt6",
			"zoi:@main/kde/powerdevil",
			"zoi:@main/kde/qqc2-desktop-style",
			"zoi:@main/kde/qt6/5compat",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/kde/qt6/declarative",
			"zoi:@main/kde/qt6/svg",
			"zoi:@main/kde/solid",
			"zoi:@main/kde/sonnet",
			"zoi:@main/kde/systemsettings",
			"zoi:@main/libwacom",
			"zoi:@main/xdg-user-dirs",
		},
		optional = {
			"zoi:@main/kde/bluedevil: Bluetooth applet",
			"zoi:@main/ibus: kimpanel IBus support",
			"zoi:@main/kde/kaccounts-integration: OpenDesktop integration plugin",
			"zoi:@main/kde/kscreen: screen management",
			"zoi:@main/kde/libaccounts-qt: OpenDesktop integration plugin",
			"zoi:@main/kde/plasma/nm: network manager applet",
			"zoi:@main/kde/plasma/pa: audio volume applet",
		},
	},
})

local src = "plasma-desktop-" .. version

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
	sh.run(
		[[
		test -e "$ROOT/usr/lib/libkglobalaccelmodel.so.6"
		test -x "$ROOT/usr/bin/kaccess"
		test -x "$ROOT/usr/bin/knetattach"
		test -x "$ROOT/usr/bin/krunner-plugininstaller"
		test -x "$ROOT/usr/bin/plasma-emojier"
		test -x "$ROOT/usr/bin/solid-action-desktop-gen"
		test -x "$ROOT/usr/bin/tastenbrett"
		test -x "$ROOT/usr/lib/kimpanel-ibus-panel"
		test -x "$ROOT/usr/lib/kimpanel-ibus-panel-launcher"
		test -x "$ROOT/usr/lib/kimpanel-scim-panel"
		test -f "$ROOT/usr/lib/qt6/plugins/attica_kde.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/kded/device_automounter.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/kded/screenreader.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/krunner/krunner_keys.so"
		test -f "$ROOT/usr/lib/qt6/qml/org/kde/plasma/activityswitcher/qmldir"
		test -f "$ROOT/usr/lib/qt6/qml/org/kde/plasma/emoji/qmldir"
		test -f "$ROOT/usr/lib/systemd/user/plasma-kaccess.service"
		test -f "$ROOT/etc/xdg/autostart/kaccess.desktop"
	]],
		{ VER = version }
	)
	return true
end
