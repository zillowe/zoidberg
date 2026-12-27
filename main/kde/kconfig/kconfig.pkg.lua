local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Gentoo's Manifest (SHA512), and the
-- release is checked against its signature, made with a key Arch Linux lists.
-- Fedora's sources file has the first 6.33.0 (4 December 2026), which KDE
-- replaced on 11 December: it changed how variables in values are expanded.
local sha512 =
	"e06277d45a3318d3caf790b62faa2772517df227459d522e30067ab78e03e0fa2083344910b4044596299af31e452784108d6fb474e3d73d25b7f899867c40db"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}

-- As Arch Linux builds it. Upstream's tests run in test() (Arch Linux does not
-- run them).
--   main: the libraries, QML modules, tools and translations
--   dev:  headers, .so links, the CMake package and Qt metatypes

metadata({
	name = "kconfig",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Configuration system",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/kconfig",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC-BY-SA-4.0 AND CC0-1.0 AND GPL-2.0-or-later AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-3.0-only AND MIT",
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
		main = { "kreadconfig6", "kwriteconfig6" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libKF6ConfigCore.so",
			"libKF6ConfigGui.so",
			"libKF6ConfigQml.so",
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
			libs = { "libKF6ConfigGui.so.6" },
			hints = { dnf = "kf6-kconfig", pacman = "kconfig" },
		},
	},
	tags = { "kde", "frameworks", "qt6", "configuration" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/kconfig-"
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
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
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
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/declarative",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
				},
			},
		},
	},
})

local src = "kconfig-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKF6*.so",
	"usr/lib/kf6/kconfig_compiler_kf6",
	"usr/lib/qt6/metatypes",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=ON",
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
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
	zlicense(src .. "/LICENSES/CC-BY-SA-4.0.txt")
	zlicense(src .. "/LICENSES/CC0-1.0.txt")
	zlicense(src .. "/LICENSES/GPL-2.0-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-2.0-only.txt")
	zlicense(src .. "/LICENSES/LGPL-2.0-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-2.1-only.txt")
	zlicense(src .. "/LICENSES/LGPL-3.0-only.txt")
	zlicense(src .. "/LICENSES/LicenseRef-KDE-Accepted-LGPL.txt")
	zlicense(src .. "/LICENSES/MIT.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			# Upstream's tests, the ones Alpine Linux runs.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			ctest --test-dir build --output-on-failure -j"$(nproc)" -E 'kconfig(core-(kconfigtest|kdesktopfiletest|test_kconf_update|ksharedconfig_in_global_object)|gui-kstandardshortcutwatchertest|compiler-basic-test)|Test(12|12_cmake|13|13_cmake|15|15_cmake)'
			# The staged files.
			test -e "$ROOT/usr/lib/libKF6ConfigCore.so.6"
			test -e "$ROOT/usr/lib/libKF6ConfigGui.so.6"
			test -e "$ROOT/usr/lib/libKF6ConfigQml.so.6"
			readelf -d "$ROOT/usr/lib/libKF6ConfigGui.so.6" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/kreadconfig6"
			test -x "$ROOT/usr/bin/kwriteconfig6"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/config/qmldir"
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			w="$(mktemp -d "$PWD/kconfig-test.XXXXXX")"
			XDG_CONFIG_HOME="$w" "$ROOT/usr/bin/kwriteconfig6" --file zoirc --group Zoi --key answer 42
			test "$(XDG_CONFIG_HOME="$w" "$ROOT/usr/bin/kreadconfig6" --file zoirc --group Zoi --key answer)" = 42
			rm -rf "$w"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KF6/KConfigCore/kauthorized.h"
			test -f "$ROOT/usr/lib/cmake/KF6Config/KF6ConfigConfig.cmake"
			test -L "$ROOT/usr/lib/libKF6ConfigCore.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
