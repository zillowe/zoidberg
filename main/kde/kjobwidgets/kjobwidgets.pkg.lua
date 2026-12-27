local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"f6a2609d78a6f9ef8fd4e86abda59b3d5ceb4af809fa64ffba61e466e7c02ce640e5c0560eca334066e24c68559af376fb9fca31255951c037edbba26ff46742"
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
	name = "kjobwidgets",
	repo = "main/kde",
	version = version,
	revision = "3",
	build_flags = { platforms = { linux = {
		cflags = { append = "-flto=auto -ffat-lto-objects" },
		ldflags = { append = "-flto=auto" },
	} } },
	debug = { sub_package = true },
	description = "Widgets for tracking KJob instances",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/kjobwidgets",
	license = "CC0-1.0 AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-3.0-only",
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
			"libKF6JobWidgets.so",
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
			libs = { "libKF6JobWidgets.so.6" },
			hints = { dnf = "kf6-kjobwidgets", pacman = "kjobwidgets" },
		},
	},
	tags = { "kde", "frameworks", "qt6", "widgets", "jobs" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/kjobwidgets-"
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
					-- for Qt's private/qtx11extras_p.h, which includes xcb.h
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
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
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/knotifications",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/qt6-base",
				},
				optional = {
					"zoi:@main/kde/pyside6: Python bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kjobwidgets",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "kjobwidgets-" .. version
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
	zlicense(src .. "/LICENSES/LGPL-2.0-only.txt")
	zlicense(src .. "/LICENSES/LGPL-2.0-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-3.0-only.txt")
	zlicense(src .. "/LICENSES/LicenseRef-KDE-Accepted-LGPL.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libKF6JobWidgets.so.6"
			readelf -d "$ROOT/usr/lib/libKF6JobWidgets.so.6" | grep -q 'libQt6Core\.so\.6'
			grep -q -- '-flto=auto -ffat-lto-objects' build/build.ninja
			# The Python module loads and works with
			# the installed KCoreAddons module.
			py="$(ls "$ROOT"/usr/lib/python3*/site-packages/KJobWidgets.*.so)"
			readelf -d "$py" | grep -q 'libKF6JobWidgets\.so\.6'
			readelf -d "$py" | grep -q 'libpyside6\.abi3\.so'
			PYTHONPATH="${py%/*}" LD_LIBRARY_PATH="$ROOT/usr/lib" QT_QPA_PLATFORM=offscreen python -c '
from PySide6.QtWidgets import QApplication
from KCoreAddons import KJobUiDelegate
from KJobWidgets import KDialogJobUiDelegate
app = QApplication([])
d = KDialogJobUiDelegate()
assert isinstance(d, KJobUiDelegate)
d.setAutoErrorHandlingEnabled(True)
assert d.isAutoErrorHandlingEnabled()
'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KF6/KJobWidgets/kabstractwidgetjobtracker.h"
			test -f "$ROOT/usr/lib/cmake/KF6JobWidgets/KF6JobWidgetsConfig.cmake"
			test -L "$ROOT/usr/lib/libKF6JobWidgets.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
