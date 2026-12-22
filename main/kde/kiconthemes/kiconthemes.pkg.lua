local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"a22c2f438c9b872e30ce0a80676a2549e9a2931376e268f7b05fc68fc46e8f04ab677819b6e62914ec764479df2f69b6d54a00bce9b03fe48b96653ac6b45ae5"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}

-- As Arch Linux builds it. Upstream's tests run in test() (Arch Linux does not
-- run them).
--   main: the libraries, plugins, QML modules, tools and translations
--   dev:  headers, .so links and the CMake package

metadata({
	name = "kiconthemes",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Support for icon themes",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/kiconthemes",
	license = "BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-3.0-only AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-3.0-only",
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
		main = { "kiconfinder6" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libKF6IconThemes.so",
			"libKF6IconWidgets.so",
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
			libs = { "libKF6IconThemes.so.6" },
			hints = { dnf = "kf6-kiconthemes", pacman = "kiconthemes" },
		},
	},
	tags = { "kde", "frameworks", "qt6", "icons", "theme" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/kiconthemes-"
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
					"zoi:@main/kde/breeze-icons:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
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
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/kde/breeze-icons",
					"zoi:@main/kde/karchive",
					"zoi:@main/kde/kcolorscheme",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-svg",
				},
				optional = {
					"zoi:@main/kde/qt6-declarative: QML bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/breeze-icons:dev",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-svg:dev",
				},
			},
		},
	},
})

local src = "kiconthemes-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKF6*.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=ON",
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

	zlicense(src .. "/LICENSES/BSD-3-Clause.txt")
	zlicense(src .. "/LICENSES/CC0-1.0.txt")
	zlicense(src .. "/LICENSES/GPL-2.0-only.txt")
	zlicense(src .. "/LICENSES/GPL-3.0-only.txt")
	zlicense(src .. "/LICENSES/LGPL-2.0-only.txt")
	zlicense(src .. "/LICENSES/LGPL-2.0-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-2.1-only.txt")
	zlicense(src .. "/LICENSES/LGPL-3.0-only.txt")
	zlicense(src .. "/LICENSES/LicenseRef-KDE-Accepted-GPL.txt")
	zlicense(src .. "/LICENSES/LicenseRef-KDE-Accepted-LGPL.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			# Upstream's tests, as Alpine Linux runs them, without
			# kiconengine_unittest.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			ctest --test-dir build --output-on-failure -j"$(nproc)" -E 'kiconengine_unittest'
			# The staged files.
			test -e "$ROOT/usr/lib/libKF6IconThemes.so.6"
			test -e "$ROOT/usr/lib/libKF6IconWidgets.so.6"
			readelf -d "$ROOT/usr/lib/libKF6IconThemes.so.6" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/kiconfinder6"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/iconthemes/qmldir"
			test -f "$ROOT/usr/lib/qt6/plugins/designer/kiconthemes6widgets.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kiconthemes6/iconengines/KIconEnginePlugin.so"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KF6/KIconThemes/kiconcolors.h"
			test -f "$ROOT/usr/lib/cmake/KF6IconThemes/KF6IconThemesConfig.cmake"
			test -L "$ROOT/usr/lib/libKF6IconThemes.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
