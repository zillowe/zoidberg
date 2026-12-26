local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"72b98012bd7528d5bffa7d69d2f458138380e5dd5d0ca5dba4d1366a8b14efd192d7e6ca6f977e9e90a6a1c7741cb36d27724f47228d4a4c387ea8d0fe67b9f4"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-2-Clause",
	"BSD-3-Clause",
	"CC0-1.0",
	"GPL-2.0-or-later",
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- KCMUtils: loading and showing configuration modules (KCMs), widget and
-- Qt Quick based, with kcmshell6, the desktop file generator and the QML
-- module.
-- Upstream's tests run in test() on Qt's offscreen platform, as Alpine
-- Linux's check() runs them (Arch Linux builds without them); the tests
-- matching kcmultidialogtest are left out, as Alpine Linux leaves them
-- out.
--   main: the libraries, programs, QML modules and data
--   dev:  the headers, .so links and CMake package

metadata({
	name = "kcmutils",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Utilities for interacting with KCModules",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/kcmutils",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND GPL-2.0-or-later AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-LGPL",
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
		main = { "kcmshell6" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libKF6KCMUtils.so",
			"libKF6KCMUtilsCore.so",
			"libKF6KCMUtilsQuick.so",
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
			libs = { "libKF6KCMUtils.so.6" },
			hints = { dnf = "kf6-kcmutils", pacman = "kcmutils" },
		},
	},
	tags = { "kde", "kf6", "frameworks", "qt", "library", "settings", "kcm" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/kcmutils-"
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
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-tools:dev",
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
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kconfigwidgets",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kguiaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kirigami",
					"zoi:@main/kde/kitemviews",
					"zoi:@main/kde/kservice",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kxmlgui",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kcmutils",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
				},
			},
		},
	},
})

local src = "kcmutils-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKF6*.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: helpers in /usr/lib/kf6, not /usr/libexec/kf6.
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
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

	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's tests, on Qt's offscreen platform with a private home
		-- and runtime directory.
		local skip = "kcmultidialogtest"
		sh.run(
			[[
			rm -rf test-home && mkdir -p test-home/run && chmod 0700 test-home/run
			HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-home/run" QT_QPA_PLATFORM=offscreen \
				ctest --test-dir build --output-on-failure ${SKIP:+-E "$SKIP"}
		]],
			{ SKIP = skip }
		)
	end
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libKF6KCMUtils.so.6"
			test -e "$ROOT/usr/lib/libKF6KCMUtilsCore.so.6"
			test -e "$ROOT/usr/lib/libKF6KCMUtilsQuick.so.6"
			readelf -d "$ROOT/usr/lib/libKF6KCMUtils.so.6" | grep -q 'libKF6KCMUtilsQuick\.so\.6'
			readelf -d "$ROOT/usr/lib/qt6/qml/org/kde/kcmutils/private/libkcmutilsprivateqmlplugin.so" | grep -q 'libKF6KIOGui\.so\.6'
			test -x "$ROOT/usr/bin/kcmshell6"
			test -x "$ROOT/usr/lib/kf6/kcmdesktopfilegenerator"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/kcmutils/qmldir"
			test ! -e "$ROOT/usr/lib/libKF6KCMUtils.so"
		]],
		dev = [[
			test -d "$ROOT/usr/include/KF6/KCMUtils"
			test -d "$ROOT/usr/include/KF6/KCMUtilsCore"
			test -d "$ROOT/usr/include/KF6/KCMUtilsQuick"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KF6KCMUtils/KF6KCMUtilsConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libKF6KCMUtils.so"
			test -L "$ROOT/usr/lib/libKF6KCMUtilsCore.so"
			test -L "$ROOT/usr/lib/libKF6KCMUtilsQuick.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
