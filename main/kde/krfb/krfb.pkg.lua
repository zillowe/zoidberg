local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"9381d2e5d6e80289311e06a677da48ebfb4afc2eb9f4cf4ccc595e5955207901cf06cb7df924fc78e655143dcadae4c012ee4b91f523eedb8ecac13ab9ecc6f9"
-- KDE Gear's release managers (listed by Arch Linux), the copies
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"LICENSES/BSD-3-Clause.txt",
	"LICENSES/CC0-1.0.txt",
	"LICENSES/GPL-2.0-or-later.txt",
	"LICENSES/GPL-3.0-or-later.txt",
	"LICENSES/LGPL-2.1-only.txt",
	"LICENSES/LGPL-3.0-only.txt",
	"LICENSES/LicenseRef-KDE-Accepted-LGPL.txt",
}

-- Krfb, KDE's desktop sharing (a VNC server through libvncserver; on Wayland it
-- captures the screen through the xdg-desktop-portal screencast and KPipeWire),
-- as Arch Linux builds it. Upstream's tests are not built: Arch Linux builds
-- without them; test() checks the staged files.

metadata({
	name = "krfb",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Desktop Sharing",
	website = "https://apps.kde.org/krfb/",
	git = "https://invent.kde.org/network/krfb",
	license = "BSD-3-Clause AND CC0-1.0 AND GPL-2.0-or-later AND GPL-3.0-or-later AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-LGPL",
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
		"krfb",
		"krfb-virtualmonitor",
	},
	provides = {
		"libkrfbprivate.so",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libkrfbprivate.so.5" },
		hints = { dnf = "krfb", pacman = "krfb" },
	},
	tags = { "kde", "qt6", "application", "network", "vnc", "remote-desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/krfb-"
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
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/libxdamage:dev",
					"zoi:@core/xorg/libxtst:dev",
					"zoi:@core/xorg/xcb-util-image:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdnssd:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kpipewire:dev",
					"zoi:@main/kde/kstatusnotifieritem:dev",
					"zoi:@main/kde/kwallet:dev",
					"zoi:@main/kde/kwayland:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/plasma-wayland-protocols",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/libvncserver:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/wayland",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxcb",
			"zoi:@core/xorg/libxtst",
			"zoi:@core/xorg/xcb-util-image",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/kdnssd",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/knotifications",
			"zoi:@main/kde/kpipewire",
			"zoi:@main/kde/kstatusnotifieritem",
			"zoi:@main/kde/kwallet",
			"zoi:@main/kde/kwayland",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/libvncserver",
			"zoi:@main/xdg-desktop-portal",
		},
	},
})

local src = "krfb-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DBUILD_TESTING=OFF" })
		cmake.build("build")
	end)
end

function package(args)
	cmake.install("build")

	for _, l in ipairs(licenses) do
		zlicense(src .. "/" .. l)
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libkrfbprivate.so.5"
			readelf -d "$ROOT/usr/lib/libkrfbprivate.so.5" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/krfb"
			test -x "$ROOT/usr/bin/krfb-virtualmonitor"
			test -f "$ROOT/usr/lib/qt6/plugins/krfb/events/x11.so"
			test -f "$ROOT/usr/lib/qt6/plugins/krfb/framebuffer/pw.so"
			test -f "$ROOT/usr/share/applications/org.kde.krfb.desktop"
			test -f "$ROOT/usr/share/applications/org.kde.krfb.virtualmonitor.desktop"
			readelf -d "$ROOT/usr/bin/krfb" | grep -q 'libvncserver'
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
