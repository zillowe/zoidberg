local version = ZOI.VERSION or "5.1.18"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512), and the tarball is checked against its signature with the key
-- Arch Linux lists for the git tag it builds.
local sha512 =
	"ee6f246e33049de7d915872232c855e1e5061f7c3ca49a84c5a23baad3da6c1ecadde80045561961f16f17515ecd7bf92a1870808d306f6c7c7a5c22eb16e380"
-- Weng Xuetian, who signs fcitx releases (listed by Arch Linux).
local signing_keys = { "2CC8A0609AD2A479C65B6D5C8E8B898CBF2412F9" }

-- Fcitx 5's configuration tools, as Arch Linux builds them, for Qt 6 and
-- KDE Frameworks 6: fcitx5-config-qt, the Plasma settings module
-- (kcm_fcitx5), fcitx5-plasma-theme-generator, the keyboard layout viewer
-- and fcitx5-migrator (moving settings over from Fcitx 4, with its
-- libFcitx5Migrator). Split (Arch Linux ships one package):
--   main: everything else
--   dev:  the migrator library's .so link (it ships no headers)
-- Upstream's tests are off by default (ENABLE_TEST, as Arch Linux), so the
-- staged files are checked.

metadata({
	name = "fcitx5-configtool",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Configuration Tool for Fcitx5",
	long_description = [[
This program sets up Fcitx 5, which types languages that need more than a keyboard layout, such as Chinese, Japanese and Korean.

- Chooses the input methods and keyboard layouts, and their order
- Changes the keys that switch between them
- Sets up add-ons, for example how the list of suggestions looks

The input methods themselves are packages of their own.
]],
	screenshots = {
		{ url = "https://fcitx-im.org/images/7/7d/Configtool_QWidgets_UI.png", caption = "Choosing input methods" },
	},
	categories = { "system", "utilities" },
	website = "https://fcitx-im.org/",
	git = "https://github.com/fcitx/fcitx5-configtool",
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Weng Xuetian and the fcitx contributors",
		website = "https://fcitx-im.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "fcitx5-config-qt", "fcitx5-migrator", "fcitx5-plasma-theme-generator", "kbd-layout-viewer5" },
		dev = {},
	},
	sub_provides = {
		main = { "libFcitx5Migrator.so" },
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
			libs = { "libFcitx5Migrator.so.1" },
			hints = { dnf = "fcitx5-configtool", pacman = "fcitx5-configtool", apt = "fcitx5-config-qt" },
		},
	},
	tags = { "c++", "input-method", "qt", "kde", "settings", "i18n" },
	sources = {
		{
			url = "https://download.fcitx-im.org/fcitx5/fcitx5-configtool/fcitx5-configtool-"
				.. version
				.. ".tar.zst",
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
					"zoi:@core/python",
					"zoi:@core/xkeyboard-config",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxkbfile:dev",
					"zoi:@main/fcitx5:dev",
					"zoi:@main/fcitx5/qt:dev",
					"zoi:@main/iso-codes",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdeclarative:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/kpackage:dev",
					"zoi:@main/kde/ksvg:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/libplasma:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/svg:dev",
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
					"zoi:@core/xkeyboard-config",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxkbfile",
					"zoi:@main/fcitx5",
					"zoi:@main/fcitx5/qt",
					"zoi:@main/iso-codes",
					"zoi:@main/kde/kdbusaddons",
					"zoi:@main/kde/kitemviews",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kwindowsystem",
					"zoi:@main/kde/qt6/base",
				},
				optional = {
					"zoi:@core/libxkbcommon: the settings module",
					"zoi:@main/kde/kcmutils: the settings module",
					"zoi:@main/kde/kdeclarative: the settings module",
					"zoi:@main/kde/kirigami: the settings module",
					"zoi:@main/kde/ksvg: the settings module",
					"zoi:@main/kde/libplasma: fcitx5-plasma-theme-generator",
					"zoi:@main/kde/qt6/svg: icons in fcitx5-config-qt",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/fcitx5-configtool",
				},
			},
		},
	},
})

local src = "fcitx5-configtool-" .. version
local dev_files = {
	"usr/lib/libFcitx5Migrator.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: Qt's own paths for the plugins and QML.
			"-DKDE_INSTALL_USE_QT_SYS_PATHS=ON",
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

	-- Upstream ships the GPL's text only (some sources are under the
	-- LGPL-2.1-or-later, which Arch Linux lists too).
	zlicense(src .. "/LICENSES/GPL-2.0-or-later.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			for b in fcitx5-config-qt fcitx5-migrator fcitx5-plasma-theme-generator kbd-layout-viewer5; do
				test -x "$ROOT/usr/bin/$b"
			done
			readelf -d "$ROOT/usr/bin/fcitx5-config-qt" | grep -q 'libFcitx5Qt6WidgetsAddons'
			readelf -d "$ROOT/usr/bin/fcitx5-plasma-theme-generator" | grep -q 'libPlasma\.so'
			test -e "$ROOT/usr/lib/libFcitx5Migrator.so.1"
			p="$ROOT/usr/lib/qt6/plugins/plasma/kcms/systemsettings/kcm_fcitx5.so"
			readelf -d "$p" | grep -q 'libKF6KCMUtils'
			test -f "$ROOT/usr/share/applications/org.fcitx.fcitx5-config-qt.desktop"
			test ! -e "$ROOT/usr/lib/libFcitx5Migrator.so"
		]],
		dev = [[
			test -L "$ROOT/usr/lib/libFcitx5Migrator.so"
		]],
	}
	sh.run(checks[sub])
	return true
end
