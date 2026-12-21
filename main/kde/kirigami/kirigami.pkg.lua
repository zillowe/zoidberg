local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"5730091bfc1a7ac8e494f71bcc1aca3502f3fdd0b01bd07d604b9f7d53f75ffeda50f2790e157747d2ed8962900cc12c2ab0a0cfa4bfdb27eb9621730d99526c"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}

-- As Arch Linux builds it. Upstream's tests are not built: they are QML
-- developer tests; Alpine Linux does not run them either; the staged files are
-- checked instead.
--   main: the libraries, QML modules and translations
--   dev:  headers, .so links, CMake packages and Qt metatypes

metadata({
	name = "kirigami",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A QtQuick based components set",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/kirigami",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND FSFAP AND GPL-2.0-or-later AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND MIT",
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
			"libKirigami.so",
			"libKirigamiControls.so",
			"libKirigamiDelegates.so",
			"libKirigamiDialogs.so",
			"libKirigamiForms.so",
			"libKirigamiFormsPrivateCards.so",
			"libKirigamiFormsPrivateFlat.so",
			"libKirigamiFormsPrivateTemplates.so",
			"libKirigamiLayouts.so",
			"libKirigamiLayoutsPrivate.so",
			"libKirigamiPlatform.so",
			"libKirigamiPrimitives.so",
			"libKirigamiPrivate.so",
			"libKirigamiTemplates.so",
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
			libs = { "libKirigami.so.6" },
			hints = { dnf = "kf6-kirigami", pacman = "kirigami" },
		},
	},
	tags = { "kde", "frameworks", "qt6", "qml", "qtquick", "ui" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/kirigami-"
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
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-shadertools:dev",
					"zoi:@main/kde/qt6-svg:dev",
					"zoi:@main/kde/qt6-tools:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgomp",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
					"zoi:@main/kde/qt6-svg",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kirigami",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-svg:dev",
				},
			},
		},
	},
})

local src = "kirigami-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKirigami*.so",
	"usr/lib/qt6/metatypes",
	"usr/share/kdevappwizard",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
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

	zlicense(src .. "/LICENSES/BSD-2-Clause.txt")
	zlicense(src .. "/LICENSES/BSD-3-Clause.txt")
	zlicense(src .. "/LICENSES/CC0-1.0.txt")
	zlicense(src .. "/LICENSES/FSFAP.txt")
	zlicense(src .. "/LICENSES/GPL-2.0-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-2.0-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-2.1-only.txt")
	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-3.0-only.txt")
	zlicense(src .. "/LICENSES/LicenseRef-KDE-Accepted-LGPL.txt")
	zlicense(src .. "/LICENSES/MIT.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libKirigami.so.6"
			test -e "$ROOT/usr/lib/libKirigamiControls.so.6"
			test -e "$ROOT/usr/lib/libKirigamiDelegates.so.6"
			test -e "$ROOT/usr/lib/libKirigamiDialogs.so.6"
			test -e "$ROOT/usr/lib/libKirigamiForms.so.6"
			test -e "$ROOT/usr/lib/libKirigamiFormsPrivateCards.so.6"
			test -e "$ROOT/usr/lib/libKirigamiFormsPrivateFlat.so.6"
			test -e "$ROOT/usr/lib/libKirigamiFormsPrivateTemplates.so.6"
			test -e "$ROOT/usr/lib/libKirigamiLayouts.so.6"
			test -e "$ROOT/usr/lib/libKirigamiLayoutsPrivate.so.6"
			test -e "$ROOT/usr/lib/libKirigamiPlatform.so.6"
			test -e "$ROOT/usr/lib/libKirigamiPrimitives.so.6"
			test -e "$ROOT/usr/lib/libKirigamiPrivate.so.6"
			test -e "$ROOT/usr/lib/libKirigamiTemplates.so.6"
			readelf -d "$ROOT/usr/lib/libKirigami.so.6" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/kirigami/controls/qmldir"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/kirigami/delegates/qmldir"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/kirigami/dialogs/qmldir"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/kirigami/forms/private/cards/qmldir"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KF6/Kirigami/Platform/platformpluginfactory.h"
			test -f "$ROOT/usr/lib/cmake/KF6Kirigami/KF6KirigamiConfig.cmake"
			test -f "$ROOT/usr/lib/cmake/KF6Kirigami2/KF6Kirigami2Config.cmake"
			test -f "$ROOT/usr/lib/cmake/KF6KirigamiPlatform/KF6KirigamiPlatformConfig.cmake"
			test -L "$ROOT/usr/lib/libKirigami.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
