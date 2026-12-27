local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"7545bb881175839fdbe8081240f1d3144c1f14dbebcb24639bccd7171e09095a1978c4dbedfa46927d6a75c91f5f37bd575c98b91eefb06353b408953bc3d56a"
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
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
	"MIT",
}

-- KWin, Plasma's Wayland compositor and window manager, as Arch Linux
-- builds it: kwin_wayland with its DRM, virtual and Wayland backends,
-- Xwayland (@main/xorg/xwayland) for X11 clients, colour management
-- (lcms2), libdisplay-info, input through libinput and libei (the EIS
-- prompter for remote input), PipeWire screencasting, the effects, scripts,
-- tabbox and decoration KCMs, with Arch Linux's cherry-picked upstream fix
-- for a screencasting regression (commit 610e4f3b, kept in patches/ with
-- Arch Linux's sha256 checked). No X11 session (kwin_x11 is a separate
-- project).
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.
--   main: the compositor, libraries, helpers, plugins, QML modules and data
--   dev:  the headers, .so link and CMake packages

metadata({
	name = "kwin",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "An easy to use, but flexible, Wayland compositor",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/kwin",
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
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "kwin_wayland", "kwin_wayland_wrapper", "kwindowprop" },
		dev = {},
	},
	sub_provides = {
		main = { "libkwin.so" },
		dev = {},
	},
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
			libs = { "libkwin.so.6" },
			hints = { dnf = "kwin", pacman = "kwin" },
		},
	},
	tags = { "kde", "plasma", "qt", "wayland", "compositor", "window-manager" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/kwin-"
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
					"zoi:@core/hwdata",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libcanberra",
					"zoi:@core/libcap",
					"zoi:@core/libdrm",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxkbcommon:x11",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd:libs",
					"zoi:@core/vulkan-headers",
					"zoi:@core/vulkan-icd-loader",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/xcb-util-cursor:dev",
					"zoi:@core/xorg/xcb-util-keysyms:dev",
					"zoi:@core/xorg/xcb-util-wm:dev",
					"zoi:@main/kde/aurorae",
					"zoi:@main/kde/breeze",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kauth:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdeclarative:dev",
					"zoi:@main/kde/kdecoration:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/kglobalaccel:dev",
					"zoi:@main/kde/kglobalacceld:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kidletime:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/knewstuff:dev",
					"zoi:@main/kde/knighttime:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kpackage:dev",
					"zoi:@main/kde/kquickcharts:dev",
					"zoi:@main/kde/krunner:dev",
					"zoi:@main/kde/kscreenlocker:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/ksvg:dev",
					"zoi:@main/kde/kwayland:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libplasma:dev",
					"zoi:@main/kde/libqaccessibilityclient:dev",
					"zoi:@main/kde/plasma-activities:dev",
					"zoi:@main/kde/plasma/wayland-protocols",
					"zoi:@main/kde/qt6-5compat:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-sensors:dev",
					"zoi:@main/kde/qt6-svg:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/libdisplay-info",
					"zoi:@main/libei",
					"zoi:@main/libepoxy",
					"zoi:@main/libevdev",
					"zoi:@main/libinput",
					"zoi:@main/mesa",
					"zoi:@main/pipewire:dev",
					"zoi:@main/xorg/libxcvt",
					"zoi:@main/xorg/xwayland",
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
					"zoi:@core/hwdata",
					"zoi:@core/lcms2",
					"zoi:@core/libcanberra",
					"zoi:@core/libcap",
					"zoi:@core/libdrm",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxkbcommon:x11",
					"zoi:@core/systemd:libs",
					"zoi:@core/vulkan-icd-loader",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxcb",
					"zoi:@core/xorg/xcb-util-cursor",
					"zoi:@core/xorg/xcb-util-keysyms",
					"zoi:@core/xorg/xcb-util-wm",
					"zoi:@main/iio-sensor-proxy",
					"zoi:@main/kde/aurorae",
					"zoi:@main/kde/breeze",
					"zoi:@main/kde/kauth",
					"zoi:@main/kde/kcmutils",
					"zoi:@main/kde/kcolorscheme",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kcrash",
					"zoi:@main/kde/kdbusaddons",
					"zoi:@main/kde/kdeclarative",
					"zoi:@main/kde/kdecoration",
					"zoi:@main/kde/kglobalaccel",
					"zoi:@main/kde/kglobalacceld",
					"zoi:@main/kde/kguiaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kidletime",
					"zoi:@main/kde/kirigami",
					"zoi:@main/kde/kitemmodels",
					"zoi:@main/kde/knewstuff",
					"zoi:@main/kde/knighttime",
					"zoi:@main/kde/knotifications",
					"zoi:@main/kde/kpackage",
					"zoi:@main/kde/kquickcharts",
					"zoi:@main/kde/krunner",
					"zoi:@main/kde/kscreenlocker",
					"zoi:@main/kde/kservice",
					"zoi:@main/kde/ksvg",
					"zoi:@main/kde/kwayland",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kwindowsystem",
					"zoi:@main/kde/kxmlgui",
					"zoi:@main/kde/libplasma",
					"zoi:@main/kde/libqaccessibilityclient",
					"zoi:@main/kde/milou",
					"zoi:@main/kde/plasma-activities",
					"zoi:@main/kde/qt6-5compat",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6-declarative",
					"zoi:@main/kde/qt6-sensors",
					"zoi:@main/kde/qt6-svg",
					"zoi:@main/kde/qt6-tools",
					"zoi:@main/libdisplay-info",
					"zoi:@main/libei",
					"zoi:@main/libepoxy",
					"zoi:@main/libevdev",
					"zoi:@main/libinput",
					"zoi:@main/mesa",
					"zoi:@main/pipewire:libs",
					"zoi:@main/wireplumber",
					"zoi:@main/xorg/libxcvt",
					"zoi:@main/xorg/xwayland",
				},
				optional = {
					"zoi:@main/kde/plasma-keyboard: virtual keyboard",
				},
			},
			dev = {
				required = {
					"zoi:@core/wayland",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdecoration:dev",
					"zoi:@main/kde/kwin",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/qt6/base:dev",
				},
			},
		},
	},
})

local src = "kwin-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libkwin.so",
}

function prepare()
	once.run("prepared", function()
		-- Arch Linux's cherry-pick of upstream commit 610e4f3b (screencasts:
		-- ignore screencast views when picking a surface's primary view).
		sh.run(
			[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/610e4f3b-screencast-primary-view.patch"]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DKDE_INSTALL_LIBEXECDIR=lib",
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

-- kwin_wayland raises its scheduling priority with CAP_SYS_NICE, which
-- upstream's install step sets with setcap; set it on the installed
-- program, as the staged file's capability is not kept in the archive.
hooks({
	post_install = {
		[[
		b=/usr/bin/kwin_wayland
		if [ -e "$b" ]; then setcap cap_sys_nice=+ep "$b" || true; fi
		]],
	},
	post_upgrade = {
		[[
		b=/usr/bin/kwin_wayland
		if [ -e "$b" ]; then setcap cap_sys_nice=+ep "$b" || true; fi
		]],
	},
})

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libkcmkwincommon.so.6"
			test -e "$ROOT/usr/lib/libkwin.so.6"
			readelf -d "$ROOT/usr/lib/libkwin.so.6" | grep -q 'liblcms2'
			readelf -d "$ROOT/usr/lib/libkwin.so.6" | grep -q 'libdisplay-info'
			readelf -d "$ROOT/usr/lib/qt6/plugins/kwin/plugins/eis.so" | grep -q 'libeis\.so\.1'
			test -x "$ROOT/usr/bin/kwin_wayland"
			test -x "$ROOT/usr/bin/kwin_wayland_wrapper"
			test -x "$ROOT/usr/bin/kwindowprop"
			test -x "$ROOT/usr/lib/kwin-applywindowdecoration"
			test -x "$ROOT/usr/lib/kwin-tabbox-preview"
			test -x "$ROOT/usr/lib/kwin_dialog_helper"
			test -x "$ROOT/usr/lib/kwin_eis_prompter"
			test -x "$ROOT/usr/lib/kwin_killer_helper"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/packagestructure/kwin_aurorae.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/packagestructure/kwin_decoration.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/packagestructure/kwin_effect.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/packagestructure/kwin_scripts.so"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/kwin/private/effects/qmldir"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/kwin/private/kdecoration/qmldir"
			test -f "$ROOT/usr/lib/systemd/user/plasma-kwin_wayland.service"
			test ! -e "$ROOT/usr/lib/libkwin.so"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -d "$ROOT/usr/include/kwin"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KWin/KWinConfigVersion.cmake"
			test -f "$ROOT/usr/lib/cmake/KWinDBusInterface/KWinDBusInterfaceConfig.cmake"
			test -L "$ROOT/usr/lib/libkwin.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
