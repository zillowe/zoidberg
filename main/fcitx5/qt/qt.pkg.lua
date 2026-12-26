local version = ZOI.VERSION or "5.1.17"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512), and the tarball is checked against its signature with the key
-- Arch Linux lists for the git tag it builds.
local sha512 =
	"8d1e5cae63d566ab2ebbaae29fdef7880b763f400ff167a99abcaf0ea5c46034af87adce3d894201d1ccdb7504b245c20578cf83ebb418c14cf511e7dc355e2b"
-- Weng Xuetian, who signs fcitx releases (listed by Arch Linux).
local signing_keys = { "2CC8A0609AD2A479C65B6D5C8E8B898CBF2412F9" }

-- Fcitx 5's Qt integration, as Arch Linux builds it: the Qt 6 and Qt 5
-- platform input context plugins, the D-Bus and widgets add-on libraries,
-- the configuration GUI wrappers, the quick phrase editor and the module
-- probing tools, with X11 support and the Qt 6 Wayland workaround (Qt 6's
-- private Wayland client API, in @main/kde/qt6/base). Split (Arch Linux
-- ships one fcitx5-qt package, needing only Qt 6):
--   main: the Qt 6 parts
--   qt5:  the Qt 5 parts, for Qt 5 applications (Qt 5 is optional in Arch
--         Linux too)
--   dev:  headers, .so links and CMake packages of both
-- Upstream's tests run in test(), as Arch Linux's check() runs them.

metadata({
	name = "qt",
	repo = "main/fcitx5",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Fcitx5 Qt Library (Qt5 & Qt6 integrations)",
	website = "https://fcitx-im.org/",
	git = "https://github.com/fcitx/fcitx5-qt",
	license = "LGPL-2.1-or-later AND BSD-3-Clause AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Weng Xuetian and the fcitx contributors",
		website = "https://fcitx-im.org/",
	},
	sub_packages = { "main", "qt5", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "fcitx5-qt6-immodule-probing" },
		qt5 = { "fcitx5-qt5-immodule-probing" },
		dev = {},
	},
	sub_provides = {
		main = { "libFcitx5Qt6DBusAddons.so", "libFcitx5Qt6WidgetsAddons.so" },
		qt5 = { "libFcitx5Qt5DBusAddons.so", "libFcitx5Qt5WidgetsAddons.so" },
		dev = {},
	},
	replaces = { "@main/fcitx5-qt<=5.1.17" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libFcitx5Qt6DBusAddons.so.1" },
			hints = { dnf = "fcitx5-qt-qt6gui", pacman = "fcitx5-qt", apt = "fcitx5-frontend-qt6" },
		},
		qt5 = {
			libs = { "libFcitx5Qt5DBusAddons.so.1" },
			hints = { dnf = "fcitx5-qt-qt5gui", pacman = "fcitx5-qt", apt = "fcitx5-frontend-qt5" },
		},
	},
	tags = { "c++", "input-method", "qt", "i18n" },
	sources = {
		{
			url = "https://download.fcitx-im.org/fcitx5/fcitx5-qt/fcitx5-qt-" .. version .. ".tar.zst",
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
					"zoi:@core/libxkbcommon",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@main/fcitx5:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/qt5/base:dev",
					"zoi:@main/kde/qt6/base:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libxkbcommon",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxcb",
					"zoi:@main/fcitx5",
					"zoi:@main/kde/qt6/base",
				},
			},
			qt5 = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libxkbcommon",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxcb",
					"zoi:@main/fcitx5",
					"zoi:@main/kde/qt5/base",
				},
			},
			dev = {
				required = {
					"zoi:@main/fcitx5/qt",
					"zoi:@main/fcitx5/qt:qt5",
				},
			},
		},
	},
})

local src = "fcitx5-qt-" .. version
local qt5_files = {
	"usr/bin/fcitx5-qt5-immodule-probing",
	"usr/lib/fcitx5-qt5-gui-wrapper",
	"usr/lib/libFcitx5Qt5*.so.*",
	"usr/lib/qt/plugins/platforminputcontexts",
	"usr/share/applications/org.fcitx.fcitx5-qt5-gui-wrapper.desktop",
}
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libFcitx5Qt*.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_INSTALL_LIBEXECDIR=/usr/lib",
			"-DENABLE_QT4=OFF",
			"-DENABLE_QT5=ON",
			"-DENABLE_QT6=ON",
			"-DENABLE_QT6_WAYLAND_WORKAROUND=ON",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(qt5_files)
		files.remove(dev_files)
	elseif sub == "qt5" then
		files.keep(qt5_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
	zlicense(src .. "/LICENSES/BSD-3-Clause.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- plugins.
		main = [[
			ctest --test-dir build --output-on-failure
			p="$ROOT/usr/lib/qt6/plugins/platforminputcontexts/libfcitx5platforminputcontextplugin.so"
			readelf -d "$p" | grep -q 'libQt6Gui'
			readelf -d "$p" | grep -q 'libFcitx5Qt6DBusAddons'
			test -x "$ROOT/usr/lib/fcitx5-qt6-gui-wrapper"
			test -e "$ROOT/usr/lib/fcitx5/qt6/libfcitx-quickphrase-editor5.so"
		]],
		qt5 = [[
			p="$ROOT/usr/lib/qt/plugins/platforminputcontexts/libfcitx5platforminputcontextplugin.so"
			readelf -d "$p" | grep -q 'libQt5Gui'
			test -x "$ROOT/usr/lib/fcitx5-qt5-gui-wrapper"
		]],
		dev = [[
			test -f "$ROOT/usr/include/Fcitx5Qt6/Fcitx5Qt6DBusAddons/fcitxqtwatcher.h"
			test -f "$ROOT/usr/lib/cmake/Fcitx5Qt6DBusAddons/Fcitx5Qt6DBusAddonsConfig.cmake"
			test -f "$ROOT/usr/lib/cmake/Fcitx5Qt5DBusAddons/Fcitx5Qt5DBusAddonsConfig.cmake"
		]],
	}
	sh.run(checks[sub])
	return true
end
