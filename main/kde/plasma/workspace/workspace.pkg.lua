local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"97c945fee65a2a42a5e12b7d1914855fe30c1432c121d484221016e1408590d6d9db1807db2a3a5ad7308dcfdf1e4a0f8f6532f59a1139c9435785c4a171524a"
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
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"GPL-3.0-or-later",
	"ISC",
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LGPL-3.0-or-later",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
	"MIT",
}

-- The Plasma workspace as Arch Linux builds it: plasmashell, krunner,
-- ksmserver, the session startup (startplasma-wayland and the systemd user
-- units), the notification, task manager, look-and-feel and workspace
-- libraries, the applets, runners, data engines, KCMs, font installer,
-- Klipper, the Breeze look-and-feel and wallpapers, with AppStream, Baloo,
-- NetworkManagerQt (IP geolocation), libqalculate, PipeWire and the X11
-- helpers Xwayland clients use (xembedsniproxy, gmenudbusmenuproxy). Locale
-- generation through glibc's locale.gen is off (-DGLIBC_LOCALE_GEN=OFF), as
-- Arch Linux does it. plasma-integration is a runtime dependency only, as
-- in Arch Linux, to avoid a build cycle.
-- Left out of the optional dependencies: the Qt 5 integration Arch Linux
-- suggests (plasma5-integration, kwayland-integration), which needs KDE
-- Frameworks 5, which Zoidberg does not have. The GTK 3 global menu module
-- (@main/appmenu-gtk-module) is optional, as Arch Linux has it.
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.
--   main: the shell, programs, libraries, plugins, QML modules and data
--   dev:  the headers, .so links and CMake packages

metadata({
	name = "workspace",
	repo = "main/kde/plasma",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "KDE Plasma Workspace",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/plasma-workspace",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND GPL-3.0-or-later AND ISC AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND LGPL-3.0-or-later AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL AND MIT",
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
		main = { "gmenudbusmenuproxy", "kcolorschemeeditor", "kde-systemd-start-condition", "kfontinst", "kfontview", "krunner", "ksmserver", "ksplashqml", "lookandfeeltool", "plasma-apply-colorscheme", "plasma-apply-cursortheme", "plasma-apply-desktoptheme", "plasma-apply-lookandfeel", "plasma-apply-wallpaperimage", "plasma-interactiveconsole", "plasma-shutdown", "plasma_session", "plasma_waitforname", "plasmashell", "plasmawindowed", "startplasma-wayland", "xembedsniproxy" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libbatterycontrol.so",
			"libkfontinst.so",
			"libkfontinstui.so",
			"libklipper.so",
			"libklookandfeel.so",
			"libkmpris.so",
			"libkworkspace6.so",
			"libnotificationmanager.so",
			"libtaskmanager.so",
		},
		dev = {},
	},
	replaces = { "@main/kde/plasma-workspace<=6.8.4" },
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
	sub_compat = {
		main = {
			commands = { "plasmashell" },
			hints = { dnf = "plasma-workspace", pacman = "plasma-workspace" },
		},
	},
	tags = { "kde", "plasma", "qt", "desktop", "shell", "wayland", "session" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/plasma-workspace-"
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
					"zoi:@core/dbus",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/icu",
					"zoi:@core/libcanberra",
					"zoi:@core/libxcrypt",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd:libs",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/libice:dev",
					"zoi:@core/xorg/libsm:dev",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxau:dev",
					"zoi:@core/xorg/libxcb:dev",
					-- Only asked for by CMake; nothing links it.
					"zoi:@core/xorg/libxcursor:dev",
					"zoi:@core/xorg/libxft:dev",
					"zoi:@core/xorg/libxtst:dev",
					"zoi:@core/xorg/xcb-util-cursor:dev",
					"zoi:@core/xorg/xcb-util-image:dev",
					"zoi:@core/xorg/xcb-util-wm:dev",
					"zoi:@core/xorg/xcb-util:dev",
					"zoi:@core/zlib",
					"zoi:@main/accountsservice:dev",
					"zoi:@main/appstream:qt",
					"zoi:@main/kde/baloo:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kactivitymanagerd",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kauth:dev",
					"zoi:@main/kde/kbookmarks:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcolorscheme:dev",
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
					"zoi:@main/kde/kholidays:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kidletime:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami-addons:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/knewstuff:dev",
					"zoi:@main/kde/knighttime:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kpackage:dev",
					"zoi:@main/kde/kparts:dev",
					"zoi:@main/kde/kpipewire:dev",
					"zoi:@main/kde/kquickcharts:dev",
					"zoi:@main/kde/krunner:dev",
					"zoi:@main/kde/kscreenlocker:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kstatusnotifieritem:dev",
					"zoi:@main/kde/ksvg:dev",
					"zoi:@main/kde/ksystemstats",
					"zoi:@main/kde/ktexteditor:dev",
					"zoi:@main/kde/ktextwidgets:dev",
					"zoi:@main/kde/kuserfeedback:dev",
					"zoi:@main/kde/kwallet:dev",
					"zoi:@main/kde/kwayland:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwin:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/layer-shell-qt:dev",
					"zoi:@main/kde/libkexiv2:dev",
					"zoi:@main/kde/libkscreen:dev",
					"zoi:@main/kde/libksysguard:dev",
					"zoi:@main/kde/libplasma:dev",
					"zoi:@main/kde/networkmanager-qt:dev",
					"zoi:@main/kde/plasma/activities-stats:dev",
					"zoi:@main/kde/plasma/activities:dev",
					"zoi:@main/kde/plasma/wayland-protocols",
					"zoi:@main/kde/prison:dev",
					"zoi:@main/kde/qcoro:dev",
					"zoi:@main/kde/qt6/5compat:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/location:dev",
					"zoi:@main/kde/qt6/positioning:dev",
					"zoi:@main/kde/qt6/shadertools:dev",
					"zoi:@main/kde/qt6/svg:dev",
					"zoi:@main/kde/qt6/tools:dev",
					"zoi:@main/kde/qt6/virtualkeyboard:dev",
					"zoi:@main/kde/solid:dev",
					"zoi:@main/kde/union:dev",
					"zoi:@main/libqalculate:dev",
					"zoi:@main/pipewire:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/dbus",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/icu",
					"zoi:@core/libcanberra",
					"zoi:@core/libxcrypt",
					"zoi:@core/systemd:libs",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libice",
					"zoi:@core/xorg/libsm",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxau",
					"zoi:@core/xorg/libxcb",
					"zoi:@core/xorg/libxft",
					"zoi:@core/xorg/libxtst",
					"zoi:@core/xorg/xcb-util",
					"zoi:@core/xorg/xcb-util-cursor",
					"zoi:@core/xorg/xcb-util-image",
					"zoi:@core/xorg/xcb-util-wm",
					"zoi:@core/zlib",
					"zoi:@main/accountsservice",
					"zoi:@main/appstream:qt",
					"zoi:@main/kde/kactivitymanagerd",
					"zoi:@main/kde/karchive",
					"zoi:@main/kde/kauth",
					"zoi:@main/kde/kbookmarks",
					"zoi:@main/kde/kcmutils",
					"zoi:@main/kde/kcolorscheme",
					"zoi:@main/kde/kcompletion",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kconfigwidgets",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kcrash",
					"zoi:@main/kde/kdbusaddons",
					"zoi:@main/kde/kde-cli-tools",
					"zoi:@main/kde/kdeclarative",
					"zoi:@main/kde/kded",
					"zoi:@main/kde/kglobalaccel",
					"zoi:@main/kde/kguiaddons",
					"zoi:@main/kde/kholidays",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kiconthemes",
					"zoi:@main/kde/kidletime",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kio/extras",
					"zoi:@main/kde/kio/fuse",
					"zoi:@main/kde/kirigami",
					"zoi:@main/kde/kirigami-addons",
					"zoi:@main/kde/kitemmodels",
					"zoi:@main/kde/kjobwidgets",
					"zoi:@main/kde/knewstuff",
					"zoi:@main/kde/knighttime",
					"zoi:@main/kde/knotifications",
					"zoi:@main/kde/kpackage",
					"zoi:@main/kde/kparts",
					"zoi:@main/kde/kpipewire",
					"zoi:@main/kde/kquickcharts",
					"zoi:@main/kde/krunner",
					"zoi:@main/kde/kscreenlocker",
					"zoi:@main/kde/kservice",
					"zoi:@main/kde/kstatusnotifieritem",
					"zoi:@main/kde/ksvg",
					"zoi:@main/kde/ksystemstats",
					"zoi:@main/kde/ktexteditor",
					"zoi:@main/kde/ktextwidgets",
					"zoi:@main/kde/kuserfeedback",
					"zoi:@main/kde/kwallet",
					"zoi:@main/kde/kwayland",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kwin",
					"zoi:@main/kde/kwindowsystem",
					"zoi:@main/kde/kxmlgui",
					"zoi:@main/kde/layer-shell-qt",
					"zoi:@main/kde/libkexiv2",
					"zoi:@main/kde/libkscreen",
					"zoi:@main/kde/libksysguard",
					"zoi:@main/kde/libplasma",
					"zoi:@main/kde/milou",
					"zoi:@main/kde/ocean-sound-theme",
					"zoi:@main/kde/plasma/activities",
					"zoi:@main/kde/plasma/activities-stats",
					"zoi:@main/kde/plasma/integration",
					"zoi:@main/kde/prison",
					"zoi:@main/kde/qt6/5compat",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/declarative",
					"zoi:@main/kde/qt6/location",
					"zoi:@main/kde/qt6/positioning",
					"zoi:@main/kde/qt6/svg",
					"zoi:@main/kde/qt6/tools",
					"zoi:@main/kde/qt6/virtualkeyboard",
					"zoi:@main/kde/solid",
					"zoi:@main/kde/union",
					"zoi:@main/libqalculate",
					"zoi:@main/pipewire:libs",
					"zoi:@main/xorg/xmessage",
					"zoi:@main/xorg/xrdb",
					"zoi:@main/xorg/xwayland",
				},
				optional = {
					"zoi:@main/appmenu-gtk-module: global menu support for some GTK3 applications",
					"zoi:@main/kde/baloo: Baloo search runner",
					"zoi:@main/kde/discover: manage applications installation from the launcher",
					"zoi:@main/kde/kdepim-addons: displaying PIM events in the calendar",
					"zoi:@main/kde/networkmanager-qt: IP based geolocation",
					"zoi:@main/kde/plasma/workspace-wallpapers: additional wallpapers",
					"zoi:@main/xdg-desktop-portal-gtk: sync font settings to Flatpak apps",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kpackage:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/libplasma:dev",
					"zoi:@main/kde/plasma/workspace",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
				},
			},
		},
	},
})

local src = "plasma-workspace-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libbatterycontrol.so",
	"usr/lib/libkfontinst.so",
	"usr/lib/libkfontinstui.so",
	"usr/lib/libklipper.so",
	"usr/lib/libklookandfeel.so",
	"usr/lib/libkworkspace6.so",
	"usr/lib/libnotificationmanager.so",
	"usr/lib/libtaskmanager.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DKDE_INSTALL_LIBEXECDIR=lib",
			"-DGLIBC_LOCALE_GEN=OFF",
			"-DBUILD_TESTING=OFF",
		})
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
			test -e "$ROOT/usr/lib/libbatterycontrol.so.6"
			test -e "$ROOT/usr/lib/libkfontinst.so.6"
			test -e "$ROOT/usr/lib/libkfontinstui.so.6"
			test -e "$ROOT/usr/lib/libklipper.so.6"
			test -e "$ROOT/usr/lib/libklookandfeel.so.6"
			test -e "$ROOT/usr/lib/libkmpris.so.6"
			test -e "$ROOT/usr/lib/libkworkspace6.so.6"
			test -e "$ROOT/usr/lib/libnotificationmanager.so.1"
			test -e "$ROOT/usr/lib/libtaskmanager.so.6"
			readelf -d "$ROOT/usr/bin/plasmashell" | grep -q 'libPlasmaQuick'
			test -x "$ROOT/usr/bin/gmenudbusmenuproxy"
			test -x "$ROOT/usr/bin/kcolorschemeeditor"
			test -x "$ROOT/usr/bin/kde-systemd-start-condition"
			test -x "$ROOT/usr/bin/kfontinst"
			test -x "$ROOT/usr/bin/kfontview"
			test -x "$ROOT/usr/bin/krunner"
			test -x "$ROOT/usr/bin/ksmserver"
			test -x "$ROOT/usr/bin/ksplashqml"
			# An absolute link, which leads nowhere in the staged root.
			test "$(readlink "$ROOT/usr/bin/lookandfeeltool")" = /usr/bin/plasma-apply-lookandfeel
			test -x "$ROOT/usr/bin/plasma-apply-colorscheme"
			test -x "$ROOT/usr/bin/plasma-apply-cursortheme"
			test -x "$ROOT/usr/bin/plasma-apply-desktoptheme"
			test -x "$ROOT/usr/bin/plasma-apply-lookandfeel"
			test -x "$ROOT/usr/bin/plasma-apply-wallpaperimage"
			test -x "$ROOT/usr/bin/plasma-interactiveconsole"
			test -x "$ROOT/usr/bin/plasma-shutdown"
			test -x "$ROOT/usr/bin/plasma_session"
			test -x "$ROOT/usr/bin/plasma_waitforname"
			test -x "$ROOT/usr/bin/plasmashell"
			test -x "$ROOT/usr/bin/plasmawindowed"
			test -x "$ROOT/usr/bin/startplasma-wayland"
			test -x "$ROOT/usr/bin/xembedsniproxy"
			test -x "$ROOT/usr/lib/baloorunner"
			test -x "$ROOT/usr/lib/kfontprint"
			test -x "$ROOT/usr/lib/ksecretprompter"
			test -x "$ROOT/usr/lib/ksmserver-logout-greeter"
			test -x "$ROOT/usr/lib/plasma-changeicons"
			test -x "$ROOT/usr/lib/plasma-dbus-run-session-if-needed"
			test -x "$ROOT/usr/lib/plasma-fallback-session-restore"
			test -x "$ROOT/usr/lib/plasma-fallback-session-save"
			test -x "$ROOT/usr/lib/plasma-setup-xwayland"
			test -f "$ROOT/usr/lib/plasma-sourceenv.sh"
			test -x "$ROOT/usr/lib/plasma-startup-sound"
			test -x "$ROOT/usr/lib/kf6/kauth/fontinst"
			test -x "$ROOT/usr/lib/kf6/kauth/fontinst_helper"
			test -x "$ROOT/usr/lib/kf6/kauth/fontinst_x11"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kded/appmenu.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kded/desktopnotifier.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kded/devicenotifications.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kded/donationmessage.so"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/breeze/components/qmldir"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/kworkspace/qmldir"
			test -f "$ROOT/usr/lib/systemd/user/plasma-baloorunner.service"
			test -f "$ROOT/usr/lib/systemd/user/plasma-core.target"
			test -f "$ROOT/usr/lib/systemd/user/plasma-gmenudbusmenuproxy.service"
			test -f "$ROOT/usr/lib/systemd/user/plasma-krunner.service"
			test -f "$ROOT/usr/lib/systemd/user/plasma-ksmserver.service"
			test -f "$ROOT/usr/lib/systemd/user/plasma-ksplash.service"
			test -f "$ROOT/usr/lib/systemd/user/plasma-plasmashell.service"
			test -f "$ROOT/usr/lib/systemd/user/plasma-restoresession.service"
			test -f "$ROOT/usr/lib/systemd/user/plasma-startupsound.service"
			test -f "$ROOT/usr/lib/systemd/user/plasma-workspace-wayland.target"
			test -f "$ROOT/usr/lib/systemd/user/plasma-workspace.target"
			test -f "$ROOT/usr/lib/systemd/user/plasma-xembedsniproxy.service"
			test -f "$ROOT/etc/xdg/autostart/gmenudbusmenuproxy.desktop"
			test -f "$ROOT/etc/xdg/autostart/org.kde.plasma-fallback-session-restore.desktop"
			test -f "$ROOT/etc/xdg/autostart/org.kde.plasmashell.desktop"
			test ! -e "$ROOT/usr/lib/libbatterycontrol.so"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -d "$ROOT/usr/include/klookandfeel"
			test -d "$ROOT/usr/include/kworkspace6"
			test -d "$ROOT/usr/include/notificationmanager"
			test -d "$ROOT/usr/include/taskmanager"
			test -f "$ROOT/usr/lib/cmake/KRunnerAppDBusInterface/KRunnerAppDBusInterfaceConfig.cmake"
			test -f "$ROOT/usr/lib/cmake/KSMServerDBusInterface/KSMServerDBusInterfaceConfig.cmake"
			grep -q "$VER" "$ROOT/usr/lib/cmake/LibKLookAndFeel/LibKLookAndFeelConfigVersion.cmake"
			grep -q "$VER" "$ROOT/usr/lib/cmake/LibKWorkspace/LibKWorkspaceConfigVersion.cmake"
			grep -q "$VER" "$ROOT/usr/lib/cmake/LibNotificationManager/LibNotificationManagerConfigVersion.cmake"
			grep -q "$VER" "$ROOT/usr/lib/cmake/LibTaskManager/LibTaskManagerConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libbatterycontrol.so"
			test -L "$ROOT/usr/lib/libkfontinst.so"
			test -L "$ROOT/usr/lib/libkfontinstui.so"
			test -L "$ROOT/usr/lib/libklipper.so"
			test -L "$ROOT/usr/lib/libklookandfeel.so"
			test -L "$ROOT/usr/lib/libkworkspace6.so"
			test -L "$ROOT/usr/lib/libnotificationmanager.so"
			test -L "$ROOT/usr/lib/libtaskmanager.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
