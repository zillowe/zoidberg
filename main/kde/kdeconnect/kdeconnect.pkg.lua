local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"6f525e2d7af7f9f2919e5adbb764f848e62b020ae99b869d15e76fcee6e07ecc3962966f06ebfae390cd327d0c3de0304c7fa9fc4d2072c4a3a03484e8915bc2"
-- KDE Gear's release managers (listed by Arch Linux), the keys
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"Apache-2.0",
	"BSD-3-Clause",
	"CC-BY-SA-4.0",
	"CC0-1.0",
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"GPL-3.0-or-later",
	"LGPL-2.1-only",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
	"MIT",
}

-- KDE Connect, which pairs the desktop with phones over the local network,
-- as Arch Linux builds it: the daemon, the application, the indicator, the
-- SMS app, the command line tool, the plugins (shared clipboard,
-- notifications, file sharing, remote input through libei and fake keys,
-- media control, PulseAudio volume, ...), the Plasma applet and the Dolphin
-- and KIO integration. Browsing a phone's files needs sshfs (@main/sshfs),
-- as in Arch Linux.
-- Upstream's tests run in test() on Qt's offscreen platform, as Alpine
-- Linux's check() runs them (Arch Linux builds without them); the ones
-- matching mdnstest|notificationstest are left out, as Alpine Linux leaves
-- them out.

metadata({
	name = "kdeconnect",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Adds communication between KDE and your smartphone",
	website = "https://kdeconnect.kde.org/",
	git = "https://invent.kde.org/network/kdeconnect-kde",
	license = "Apache-2.0 AND BSD-3-Clause AND CC-BY-SA-4.0 AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND GPL-3.0-or-later AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = { "kdeconnect-app", "kdeconnect-cli", "kdeconnect-handler", "kdeconnect-indicator", "kdeconnect-sms", "kdeconnectd" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "kdeconnect-cli" },
		hints = { dnf = "kde-connect", pacman = "kdeconnect" },
	},
	tags = { "kde", "phone", "android", "network", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kdeconnect-kde-"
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
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/libxkbcommon",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxtst:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdeclarative:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami-addons:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kpackage:dev",
					"zoi:@main/kde/kpeople:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kstatusnotifieritem:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/modemmanager-qt:dev",
					"zoi:@main/kde/pulseaudio-qt:dev",
					"zoi:@main/kde/qqc2-desktop-style:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-connectivity:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-multimedia:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/solid:dev",
					"zoi:@main/libei",
					"zoi:@main/libevdev",
					"zoi:@main/libfakekey:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/dbus",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/libxkbcommon",
			"zoi:@core/openssl",
			"zoi:@core/wayland",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxtst",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/kdeclarative",
			"zoi:@main/kde/kguiaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kirigami-addons",
			"zoi:@main/kde/kitemmodels",
			"zoi:@main/kde/kjobwidgets",
			"zoi:@main/kde/knotifications",
			"zoi:@main/kde/kpeople",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/kstatusnotifieritem",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/modemmanager-qt",
			"zoi:@main/kde/pulseaudio-qt",
			"zoi:@main/kde/qqc2-desktop-style",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-connectivity",
			"zoi:@main/kde/qt6-declarative",
			"zoi:@main/kde/qt6-multimedia",
			"zoi:@main/kde/solid",
			"zoi:@main/libei",
			"zoi:@main/libevdev",
			"zoi:@main/libfakekey",
		},
		optional = {
			"zoi:@main/sshfs: the remote file system browser",
			"zoi:@main/kde/qt6-tools: some run command plugin actions",
		},
	},
})

local src = "kdeconnect-kde-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: helpers in /usr/lib, not /usr/libexec.
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
			"-DBUILD_TESTING=ON",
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
	-- Upstream's tests, on Qt's offscreen platform with a private home
	-- and runtime directory.
	sh.run([[
		rm -rf test-home && mkdir -p test-home/run && chmod 0700 test-home/run
		HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-home/run" QT_QPA_PLATFORM=offscreen \
			ctest --test-dir build --output-on-failure -E 'mdnstest|notificationstest'
	]])
	-- The staged files, and what the programs link.
	sh.run(
		[[
		test -e "$ROOT/usr/lib/libkdeconnectcore.so.26"
		test -x "$ROOT/usr/bin/kdeconnect-app"
		test -x "$ROOT/usr/bin/kdeconnect-cli"
		test -x "$ROOT/usr/bin/kdeconnect-handler"
		test -x "$ROOT/usr/bin/kdeconnect-indicator"
		test -x "$ROOT/usr/bin/kdeconnect-sms"
		test -x "$ROOT/usr/bin/kdeconnectd"
		readelf -d "$ROOT/usr/bin/kdeconnectd" | grep -q 'libkdeconnectcore'
		test -f "$ROOT/usr/lib/qt6/plugins/kdeconnect/kdeconnect_battery.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kdeconnect/kdeconnect_clipboard.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kdeconnect/kdeconnect_connectivity_report.so"
		test -f "$ROOT/usr/lib/qt6/qml/org/kde/kdeconnect/private/findthisdevice/qmldir"
		test -f "$ROOT/usr/lib/qt6/qml/org/kde/kdeconnect/qmldir"
		test -f "$ROOT/usr/share/applications/org.kde.kdeconnect.app.desktop"
		test -f "$ROOT/usr/share/applications/org.kde.kdeconnect.daemon.desktop"
	]],
		{ VER = version }
	)
	return true
end
