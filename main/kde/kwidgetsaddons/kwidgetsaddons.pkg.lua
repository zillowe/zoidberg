local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"45f36f7b792c29c0c53296cdfd6410d34c4890d60150fe5fb87ca4654a5755c5f8f086ea16cb369a692b5de5d1329ce00f1f09bc78e3b2d69e2734a65667c5b6"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}

-- As Arch Linux builds it, with the Python bindings (PySide6). Upstream's
-- tests run in test() (Arch Linux does not run them).
--   main: the library, plugins, translations and the Python module
--   dev:  headers, .so links, the CMake package, and the bindings' header
--         and typesystem (for bindings that build on them)

metadata({
	name = "kwidgetsaddons",
	repo = "main/kde",
	version = version,
	revision = "3",
	build_flags = { platforms = { linux = {
		cflags = { append = "-flto=auto -ffat-lto-objects" },
		ldflags = { append = "-flto=auto" },
	} } },
	debug = { sub_package = true },
	description = "Addons to QtWidgets",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/kwidgetsaddons",
	license = "BSD-2-Clause AND CC0-1.0 AND GPL-2.0-or-later AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND LGPL-3.0-or-later",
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
			"libKF6WidgetsAddons.so",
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
			libs = { "libKF6WidgetsAddons.so.6" },
			hints = { dnf = "kf6-kwidgetsaddons", pacman = "kwidgetsaddons" },
		},
	},
	tags = { "kde", "frameworks", "qt6", "widgets" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/kwidgetsaddons-"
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
					"zoi:@main/kde/extra-cmake-modules",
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
					"zoi:@main/kde/qt6-base",
				},
				optional = {
					"zoi:@main/kde/pyside6: Python bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "kwidgetsaddons-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKF6*.so",
	"usr/share/PySide6",
}

function build()
	once.run("built", function()
		-- The column resizer test gives the new layout two rounds of the event
		-- loop, which can be too few: it waits for the result instead.
		sh.run([[
			t="$SRC/autotests/kcolumnresizertest.cpp"
			grep -q 'QCOMPARE(widget1->x(), widget2x);' "$t"
			sed -i 's/QCOMPARE(widget\([12]\)->x(), widget2x);/QTRY_COMPARE(widget\1->x(), widget2x);/' "$t"
		]], { SRC = src })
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

	zlicense(src .. "/LICENSES/BSD-2-Clause.txt")
	zlicense(src .. "/LICENSES/CC0-1.0.txt")
	zlicense(src .. "/LICENSES/GPL-2.0-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-2.0-only.txt")
	zlicense(src .. "/LICENSES/LGPL-2.0-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-2.1-only.txt")
	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-3.0-only.txt")
	zlicense(src .. "/LICENSES/LGPL-3.0-or-later.txt")
	zlicense(src .. "/LICENSES/LicenseRef-KDE-Accepted-LGPL.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			# Upstream's tests, the ones Alpine Linux runs.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			ctest --test-dir build --output-on-failure -j"$(nproc)" -E '(ktwofinger(tap|swipe)|kdatecombobox|kmessagewidgetauto|kselectaction_unit|ktooltipwidget)test'
			# The staged files.
			test -e "$ROOT/usr/lib/libKF6WidgetsAddons.so.6"
			readelf -d "$ROOT/usr/lib/libKF6WidgetsAddons.so.6" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/plugins/designer/kwidgetsaddons6widgets.so"
			grep -q -- '-flto=auto -ffat-lto-objects' build/build.ninja
			# The Python module loads and works.
			py="$(ls "$ROOT"/usr/lib/python3*/site-packages/KWidgetsAddons.*.so)"
			readelf -d "$py" | grep -q 'libKF6WidgetsAddons\.so\.6'
			readelf -d "$py" | grep -q 'libpyside6\.abi3\.so'
			PYTHONPATH="${py%/*}" LD_LIBRARY_PATH="$ROOT/usr/lib" QT_QPA_PLATFORM=offscreen python -c '
from PySide6.QtGui import QColor
from PySide6.QtWidgets import QApplication
from KWidgetsAddons import KLed
app = QApplication([])
led = KLed(QColor("red"))
assert led.color() == QColor("red")
before = led.state()
led.toggle()
assert led.state() != before
'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KF6/KWidgetsAddons/kacceleratormanager.h"
			test -f "$ROOT/usr/lib/cmake/KF6WidgetsAddons/KF6WidgetsAddonsConfig.cmake"
			test -L "$ROOT/usr/lib/libKF6WidgetsAddons.so"
			test -f "$ROOT/usr/include/PySide6/KWidgetsAddons/kwidgetsaddons_python.h"
			test -f "$ROOT/usr/share/PySide6/typesystems/typesystem_kwidgetsaddons.xml"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
