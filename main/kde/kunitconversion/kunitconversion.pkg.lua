local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"881632cec9fa7cb91315be512524ea4f0f1af701341fd27a90444d79019993846004b9fb84ac38afec71b947c96a54d04b1bae7c5bef1a04d205231b814d8db9"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}

-- As Arch Linux builds it, with the Python bindings (PySide6). Upstream's
-- tests run in test() (Arch Linux does not run them).
--   main: the library, translations and the Python module
--   dev:  headers, .so links and the CMake package

metadata({
	name = "kunitconversion",
	repo = "main/kde",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Support for unit conversion",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/kunitconversion",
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
			"libKF6UnitConversion.so",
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
			libs = { "libKF6UnitConversion.so.6" },
			hints = { dnf = "kf6-kunitconversion", pacman = "kunitconversion" },
		},
	},
	tags = { "kde", "frameworks", "qt6", "units" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/kunitconversion-"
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
					-- The Python bindings.
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/setuptools",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/ki18n:dev",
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
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/qt6-base",
				},
				optional = {
					"zoi:@main/kde/pyside6: Python bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kunitconversion",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "kunitconversion-" .. version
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

	zlicense(src .. "/LICENSES/CC0-1.0.txt")
	zlicense(src .. "/LICENSES/LGPL-2.0-or-later.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			# Upstream's tests, only currencytableinittest: the others fetch
			# currency rates from the network (Alpine Linux gives them network
			# access).
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			# It copies its table here (Qt's test mode) and does not make it.
			mkdir -p "$HOME/.qttest/share/libkunitconversion"
			ctest --test-dir build --output-on-failure -j1 -E 'valuetest|categorytest|convertertest'
			# The staged files.
			test -e "$ROOT/usr/lib/libKF6UnitConversion.so.6"
			readelf -d "$ROOT/usr/lib/libKF6UnitConversion.so.6" | grep -q 'libQt6Core\.so\.6'
			# The Python module.
			py="$(ls "$ROOT"/usr/lib/python3*/site-packages/KUnitConversion.*.so)"
			readelf -d "$py" | grep -q 'libKF6UnitConversion\.so\.6'
			readelf -d "$py" | grep -q 'libpyside6\.abi3\.so'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KF6/KUnitConversion/kunitconversion/converter.h"
			test -f "$ROOT/usr/lib/cmake/KF6UnitConversion/KF6UnitConversionConfig.cmake"
			test -L "$ROOT/usr/lib/libKF6UnitConversion.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
