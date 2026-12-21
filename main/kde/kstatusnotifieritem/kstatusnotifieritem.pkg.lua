local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"bdd41b1a858578d952c0df198b5ccb5a3d33f34f710ed916a8d854f18b591aac82857f0246b1768c3145d72e716626666c965f2c47f01691f4d4e65c7abf8760"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}

-- As Arch Linux builds it, with the Python bindings (PySide6). Upstream's
-- tests are not built: upstream's tests directory holds no automatic tests;
-- the staged files are checked instead.
--   main: the library, translations and the Python module
--   dev:  headers, .so links and the CMake package

metadata({
	name = "kstatusnotifieritem",
	repo = "main/kde",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Implementation of Status Notifier Items",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/kstatusnotifieritem",
	license = "CC0-1.0 AND LGPL-2.0-or-later",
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
			"libKF6StatusNotifierItem.so",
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
			libs = { "libKF6StatusNotifierItem.so.6" },
			hints = { dnf = "kf6-kstatusnotifieritem", pacman = "kstatusnotifieritem" },
		},
	},
	tags = { "kde", "frameworks", "qt6", "tray", "dbus" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/kstatusnotifieritem-"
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
					-- The Python bindings.
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/setuptools",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/pyside6:dev",
					"zoi:@main/kde/qt6-base:dev",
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
					"zoi:@core/xorg/libx11",
					"zoi:@main/kde/kwindowsystem",
					"zoi:@main/kde/qt6-base",
				},
				optional = {
					"zoi:@main/kde/pyside6: Python bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kstatusnotifieritem",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "kstatusnotifieritem-" .. version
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

	zlicense(src .. "/LICENSES/CC0-1.0.txt")
	zlicense(src .. "/LICENSES/LGPL-2.0-or-later.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libKF6StatusNotifierItem.so.6"
			readelf -d "$ROOT/usr/lib/libKF6StatusNotifierItem.so.6" | grep -q 'libQt6Core\.so\.6'
			# The Python module.
			py="$(ls "$ROOT"/usr/lib/python3*/site-packages/KStatusNotifierItem.*.so)"
			readelf -d "$py" | grep -q 'libKF6StatusNotifierItem\.so\.6'
			readelf -d "$py" | grep -q 'libpyside6\.abi3\.so'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KF6/KStatusNotifierItem/kstatusnotifieritem.h"
			test -f "$ROOT/usr/lib/cmake/KF6StatusNotifierItem/KF6StatusNotifierItemConfig.cmake"
			test -L "$ROOT/usr/lib/libKF6StatusNotifierItem.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
