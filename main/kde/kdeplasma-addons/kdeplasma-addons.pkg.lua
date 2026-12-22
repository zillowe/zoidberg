local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"5a0daab2522ba714a9dda4ccb064ae71a3c89569655b0694665c71665d1b299824b975ec574c7864c5f12196ad06077883f3bc8e81ccb7e9cb7db8ced86aa32e"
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
	"LGPL-3.0-or-later",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
	"MIT",
}

-- Plasma's add-ons, as Arch Linux builds them: the extra applets
-- (calculator, color picker, comic strip, dictionary, web browser,
-- weather, timers, notes, fifteen puzzle, ...), wallpapers (picture of
-- the day and its providers), KRunner plugins, KWin effects and window
-- switchers, calendar plugins (alternate calendars through ICU,
-- astronomical events, holidays), the profiles and Kameleon kded modules
-- (Kameleon's QMK keyboard helper is a Rust program, built through
-- Corrosion with its crates fetched in prepare()), and the potd and
-- weather libraries that other add-ons build on. As Arch Linux, Qt
-- WebEngine and NetworkManagerQt are build-time only (the applets that use
-- them work once they are installed). Its tests are not built, as Arch
-- Linux; the staged files are checked.
--   main: the add-ons and libraries
--   dev:  the potd and weather headers, .so links and CMake packages

metadata({
	name = "kdeplasma-addons",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "All kind of addons to improve your Plasma experience",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/kdeplasma-addons",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND GPL-3.0-or-later AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND LGPL-3.0-or-later AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL AND MIT",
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
		main = {},
		dev = {},
	},
	sub_provides = {
		main = {
			"libplasmapotdprovidercore.so",
			"libplasmaweatherdata.so",
			"libplasmaweatherion.so",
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
			libs = { "libplasmaweatherion.so.6" },
			hints = { dnf = "kdeplasma-addons", pacman = "kdeplasma-addons" },
		},
	},
	tags = { "kde", "plasma", "applets", "widgets", "wallpapers", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/kdeplasma-addons-"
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
					"zoi:@core/icu",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
					"zoi:@core/systemd:libs",
					"zoi:@main/corrosion",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kauth:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdeclarative:dev",
					"zoi:@main/kde/kglobalaccel:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/kholidays:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami-addons:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/knewstuff:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kpackage:dev",
					"zoi:@main/kde/krunner:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/ksvg:dev",
					"zoi:@main/kde/kunitconversion:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libplasma:dev",
					"zoi:@main/kde/networkmanager-qt:dev",
					"zoi:@main/kde/plasma-workspace:dev",
					"zoi:@main/kde/purpose:dev",
					"zoi:@main/kde/qt6-5compat:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-quick3d:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/qt6-webengine:dev",
					"zoi:@main/kde/sonnet:dev",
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
					"zoi:@core/icu",
					"zoi:@core/systemd:libs",
					"zoi:@main/kde/kauth",
					"zoi:@main/kde/kcmutils",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kdbusaddons",
					"zoi:@main/kde/kdeclarative",
					"zoi:@main/kde/kglobalaccel",
					"zoi:@main/kde/kguiaddons",
					"zoi:@main/kde/kholidays",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kiconthemes",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kirigami",
					"zoi:@main/kde/kirigami-addons",
					"zoi:@main/kde/kitemmodels",
					"zoi:@main/kde/kjobwidgets",
					"zoi:@main/kde/knewstuff",
					"zoi:@main/kde/knotifications",
					"zoi:@main/kde/kpackage",
					"zoi:@main/kde/krunner",
					"zoi:@main/kde/kservice",
					"zoi:@main/kde/ksvg",
					"zoi:@main/kde/kunitconversion",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kwin",
					"zoi:@main/kde/kwindowsystem",
					"zoi:@main/kde/kxmlgui",
					"zoi:@main/kde/libplasma",
					"zoi:@main/kde/plasma-workspace",
					"zoi:@main/kde/purpose",
					"zoi:@main/kde/qt6-5compat",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
					"zoi:@main/kde/qt6-quick3d",
					"zoi:@main/kde/sonnet",
				},
				optional = {
					"zoi:@core/quota-tools: the disk quota applet",
					"zoi:@main/kde/networkmanager-qt: the picture of the day's metered connection check",
					"zoi:@main/kde/qt6-webengine: the dictionary and web browser applets",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdeplasma-addons",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "kdeplasma-addons-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libplasmapotdprovidercore.so",
	"usr/lib/libplasmaweatherdata.so",
	"usr/lib/libplasmaweatherion.so",
}

function prepare()
	-- The Kameleon QMK helper's crates (its Cargo.lock), fetched into the
	-- build directory so the build below runs offline.
	once.run("fetched", function()
		sh.run(
			[[
			export CARGO_HOME="$PWD/cargo-home"
			cargo fetch --locked --manifest-path "$SRC/kdeds/kameleon/qmk/kameleon-qmk-helper/Cargo.toml"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	-- Corrosion runs cargo when configuring (cargo metadata) and building,
	-- offline, with the crates prepare() fetched; the configure options are
	-- the cmake helper's (/usr, lib, build type None, Ninja).
	once.run("built", function()
		sh.run(
			[[
			export CARGO_HOME="$PWD/cargo-home" CARGO_NET_OFFLINE=true
			cmake -S "$SRC" -B build -G Ninja \
				-DCMAKE_INSTALL_PREFIX=/usr \
				-DCMAKE_INSTALL_LIBDIR=lib \
				-DCMAKE_BUILD_TYPE=None \
				-DKDE_INSTALL_LIBEXECDIR=lib \
				-DBUILD_TESTING=OFF
			cmake --build build -j"$(nproc)"
		]],
			{ SRC = src }
		)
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
			test -e "$ROOT/usr/lib/libplasmaweatherion.so.6"
			test -e "$ROOT/usr/lib/libplasmapotdprovidercore.so.2"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kded/kameleon.so"
			test -x "$ROOT/usr/lib/kf6/kauth/kameleonhelper"
			test -f "$ROOT/usr/share/dbus-1/system-services/org.kde.kameleon.qmk.helper.service"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/krunner/krunner_dictionary.so"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/plasma/wallpapers/potd/libplasma_wallpaper_potdplugin.so"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/plasma/potdprovider/potdprovider.h"
			test -f "$ROOT/usr/include/plasma/weather/ion.h"
			test -f "$ROOT/usr/lib/cmake/PlasmaWeather/PlasmaWeatherConfig.cmake"
			test -f "$ROOT/usr/lib/cmake/PlasmaPotdProvider/PlasmaPotdProviderConfig.cmake"
			test -L "$ROOT/usr/lib/libplasmaweatherion.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
