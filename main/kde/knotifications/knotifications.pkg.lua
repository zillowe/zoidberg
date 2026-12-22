local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"be71213c29d04e2d0a7df14c986cfb333503f74137ea6f6729f77a91e613328de0784f5e030d47ce4737252e492913c607a011b0f2b36c35d118c1f4873c04a8"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}

-- As Arch Linux builds it, with the Python bindings (PySide6). Upstream's
-- tests are not built: upstream's tests directory holds no automatic tests;
-- the staged files are checked instead.
--   main: the library, QML modules and the Python module
--   dev:  headers, .so links and the CMake package

metadata({
	name = "knotifications",
	repo = "main/kde",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Abstraction for system notifications",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/knotifications",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-3.0-only",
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
			"libKF6Notifications.so",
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
			libs = { "libKF6Notifications.so.6" },
			hints = { dnf = "kf6-knotifications", pacman = "knotifications" },
		},
	},
	tags = { "kde", "frameworks", "qt6", "notifications" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/knotifications-"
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
					"zoi:@core/libcanberra",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					-- The Python bindings.
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/setuptools",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/pyside6:dev",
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
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libcanberra",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/qt6-base",
				},
				optional = {
					"zoi:@main/kde/pyside6: Python bindings",
					"zoi:@main/kde/qt6-declarative: QML bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/knotifications",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "knotifications-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKF6*.so",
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
	zlicense(src .. "/LICENSES/LGPL-2.0-only.txt")
	zlicense(src .. "/LICENSES/LGPL-2.0-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-2.1-only.txt")
	zlicense(src .. "/LICENSES/LGPL-3.0-only.txt")
	zlicense(src .. "/LICENSES/LicenseRef-KDE-Accepted-LGPL.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libKF6Notifications.so.6"
			readelf -d "$ROOT/usr/lib/libKF6Notifications.so.6" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/notification/qmldir"
			# The Python module.
			py="$(ls "$ROOT"/usr/lib/python3*/site-packages/KNotifications.*.so)"
			readelf -d "$py" | grep -q 'libKF6Notifications\.so\.6'
			readelf -d "$py" | grep -q 'libpyside6\.abi3\.so'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KF6/KNotifications/knotification.h"
			test -f "$ROOT/usr/lib/cmake/KF6Notifications/KF6NotificationsConfig.cmake"
			test -L "$ROOT/usr/lib/libKF6Notifications.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
