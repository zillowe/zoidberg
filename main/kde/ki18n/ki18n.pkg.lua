local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"8f82b9ecff315a2b6aa02c7e32040714690886e4177283c58df4f43a5a8ca9b604ddb258f0bed5693e621ae0c144fc3f9dd6202e75ec2818b6fbc8d0abe914e4"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}

-- As Arch Linux builds it. Upstream's tests run in test() (Arch Linux does not
-- run them).
--   main: the libraries, plugins, QML modules and translations
--   dev:  headers, .so links and the CMake package

metadata({
	name = "ki18n",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Advanced internationalization framework",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/ki18n",
	license = "BSD-3-Clause AND CC0-1.0 AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-3.0-only AND ODbL-1.0",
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
			"libKF6I18n.so",
			"libKF6I18nLocaleData.so",
			"libKF6I18nQml.so",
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
			libs = { "libKF6I18n.so.6" },
			hints = { dnf = "kf6-ki18n", pacman = "ki18n" },
		},
	},
	tags = { "kde", "frameworks", "qt6", "i18n", "translation" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/ki18n-"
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
					"zoi:@core/python",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/tools:dev",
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
					-- country and subdivision names
					"zoi:@main/iso-codes",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/declarative",
				},
			},
			dev = {
				required = {
					-- ki18n_install() compiles .ts files with it
					"zoi:@core/python",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@main/iso-codes",
		},
	},
})

local src = "ki18n-" .. version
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
	zlicense(src .. "/LICENSES/LGPL-2.0-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-2.1-only.txt")
	zlicense(src .. "/LICENSES/LGPL-3.0-only.txt")
	zlicense(src .. "/LICENSES/LicenseRef-KDE-Accepted-LGPL.txt")
	zlicense(src .. "/LICENSES/ODbL-1.0.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			# Upstream's tests, as Alpine Linux runs them, without the catalog
			# and country tests.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			# An install hook makes the locales, which does not run here. The
			# tests translate to French and Catalan; in the C locale, gettext
			# does not translate at all.
			for l in en_US fr_FR ca_ES; do localedef -i "$l" -f UTF-8 "$l.UTF-8"; done
			unset LC_ALL LANGUAGE
			export LANG=en_US.UTF-8
			ctest --test-dir build --output-on-failure -j"$(nproc)" -E '(kcatalog|kcountry|kcountrysubdivision)test'
			# The staged files.
			test -e "$ROOT/usr/lib/libKF6I18n.so.6"
			test -e "$ROOT/usr/lib/libKF6I18nLocaleData.so.6"
			test -e "$ROOT/usr/lib/libKF6I18nQml.so.6"
			readelf -d "$ROOT/usr/lib/libKF6I18n.so.6" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/i18n/localeData/qmldir"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/ki18n/qmldir"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/ktranscript.so"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KF6/KI18n/klazylocalizedstring.h"
			test -f "$ROOT/usr/lib/cmake/KF6I18n/KF6I18nConfig.cmake"
			test -L "$ROOT/usr/lib/libKF6I18n.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
