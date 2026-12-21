local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"c0bc9b6992b43efb51c17a21a21ed0c919075d414f15c7be480df5fb4a21a68247888a695c15db85f2b0d034948533025789532a4261f23e04d310d67f858c7c"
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
	"LICENSES/GFDL-1.2-or-later.txt",
	"LICENSES/GPL-2.0-or-later.txt",
	"LICENSES/LGPL-2.1-only.txt",
	"LICENSES/LGPL-3.0-only.txt",
	"LICENSES/LicenseRef-KDE-Accepted-LGPL.txt",
}

-- KRDC, KDE's remote desktop client, as Arch Linux builds it: the RDP (FreeRDP
-- 3, with libkscreen for the monitor layout), VNC (libvncserver) and SPICE
-- (spice-gtk) plugins are built, and their libraries are optional at run time
-- as in Arch Linux (a plugin whose library is missing is not offered).
-- Upstream's tests are not built: Arch Linux builds without them; test() checks
-- the staged files.
--   main: the library, programs, plugins and data
--   dev:  headers, .so links and the CMake package

metadata({
	name = "krdc",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Remote Desktop Client",
	website = "https://apps.kde.org/krdc/",
	git = "https://invent.kde.org/network/krdc",
	license = "BSD-3-Clause AND CC0-1.0 AND GFDL-1.2-or-later AND GPL-2.0-or-later AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-LGPL",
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
		main = { "krdc" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libkrdccore.so",
		},
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libkrdccore.so.6" },
			hints = { dnf = "krdc", pacman = "krdc" },
		},
	},
	tags = { "kde", "qt6", "application", "network", "remote-desktop", "rdp", "vnc" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/krdc-"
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
					"zoi:@core/libssh",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/wayland",
					"zoi:@main/freerdp:dev",
					"zoi:@main/gnome/spice-gtk:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kbookmarks:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdnssd:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/knotifyconfig:dev",
					"zoi:@main/kde/kstatusnotifieritem:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libkscreen:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/qtkeychain-qt6:dev",
					"zoi:@main/libvncserver:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libssh",
					"zoi:@core/wayland",
					"zoi:@main/kde/kbookmarks",
					"zoi:@main/kde/kcmutils",
					"zoi:@main/kde/kcompletion",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kconfigwidgets",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kcrash",
					"zoi:@main/kde/kdnssd",
					"zoi:@main/kde/kguiaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/knotifyconfig",
					"zoi:@main/kde/kstatusnotifieritem",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kxmlgui",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qtkeychain-qt6",
				},
				optional = {
					"zoi:@main/freerdp: RDP support",
					"zoi:@main/gnome/spice-gtk: SPICE support",
					"zoi:@main/kde/keditbookmarks: to edit bookmarks",
					"zoi:@main/kde/libkscreen: RDP support",
					"zoi:@main/libvncserver: VNC support",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kbookmarks:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdnssd:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/knotifyconfig:dev",
					"zoi:@main/kde/krdc",
					"zoi:@main/kde/kstatusnotifieritem:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qtkeychain-qt6:dev",
				},
			},
		},
	},
})

local src = "krdc-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libkrdccore.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DBUILD_TESTING=OFF" })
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
		zlicense(src .. "/" .. l)
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libkrdccore.so.6"
			readelf -d "$ROOT/usr/lib/libkrdccore.so.6" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/krdc"
			test -f "$ROOT/usr/lib/qt6/plugins/krdc/kcms/libkcm_krdc_rdpplugin.so"
			test -f "$ROOT/usr/lib/qt6/plugins/krdc/krdc_rdpplugin.so"
			test -f "$ROOT/usr/share/applications/org.kde.krdc.desktop"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libkrdccore.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/krdc/connectionerror.h"
			test -L "$ROOT/usr/lib/libkrdccore.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
