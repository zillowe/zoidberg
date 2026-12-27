local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"fdd34c90698c868d500c002eb878ebf7e7b9e9832831d82928e8ba8e65b3c646212cafb02a00c00553da4d273be7d80c3e8ebfc4f3d3b1ef99aa6018e6260c13"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}

-- As Arch Linux builds it, with the Python bindings (PySide6). Upstream's
-- tests run in test() (Arch Linux does not run them).
--   main: the library, QML modules, translations and the Python module
--   dev:  headers, .so links, the CMake package, pkg-config files, Qt
--         metatypes, and the bindings' header and typesystem (for bindings
--         that build on them)

metadata({
	name = "kcoreaddons",
	repo = "main/kde",
	version = version,
	revision = "3",
	build_flags = { platforms = { linux = {
		cflags = { append = "-flto=auto -ffat-lto-objects" },
		ldflags = { append = "-flto=auto" },
	} } },
	debug = { sub_package = true },
	description = "Addons to QtCore",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/kcoreaddons",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND GPL-2.0-or-later AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND MPL-1.1",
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
			"libKF6CoreAddons.so",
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
			libs = { "libKF6CoreAddons.so.6" },
			hints = { dnf = "kf6-kcoreaddons", pacman = "kcoreaddons" },
		},
	},
	tags = { "kde", "frameworks", "qt6", "core" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/kcoreaddons-"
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
					"zoi:@core/systemd:libs",
					"zoi:@core/util-linux:libs",
					"zoi:@main/kde/extra-cmake-modules",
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
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/systemd:libs",
					"zoi:@core/util-linux:libs",
					"zoi:@main/kde/qt6-base",
				},
				optional = {
					"zoi:@main/kde/pyside6: Python bindings",
					"zoi:@main/kde/qt6-declarative: QML bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "kcoreaddons-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
	"usr/lib/libKF6*.so",
	"usr/lib/qt6/metatypes",
	"usr/share/PySide6",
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

	zlicense(src .. "/LICENSES/BSD-2-Clause.txt")
	zlicense(src .. "/LICENSES/BSD-3-Clause.txt")
	zlicense(src .. "/LICENSES/CC0-1.0.txt")
	zlicense(src .. "/LICENSES/GPL-2.0-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-2.0-only.txt")
	zlicense(src .. "/LICENSES/LGPL-2.0-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-2.1-only.txt")
	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-3.0-only.txt")
	zlicense(src .. "/LICENSES/LicenseRef-KDE-Accepted-LGPL.txt")
	zlicense(src .. "/LICENSES/LicenseRef-Qt-Commercial.txt")
	zlicense(src .. "/LICENSES/MPL-1.1.txt")
	zlicense(src .. "/LICENSES/Qt-LGPL-exception-1.1.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			# Upstream's tests, the ones Alpine Linux runs
			# (klistopenfilesjobtest_unix needs more than 8000 open files; the
			# directory watch tests depend on the builder's file system).
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			ctest --test-dir build --output-on-failure -j"$(nproc)" -E 'klistopenfilesjobtest_unix|kdirwatch_(qfswatch|stat|inotify)_unittest|knetworkmountstestpaths|kformattest|kjobtest|kpluginmetadatatest|kfileutilstest'
			# The staged files.
			test -e "$ROOT/usr/lib/libKF6CoreAddons.so.6"
			readelf -d "$ROOT/usr/lib/libKF6CoreAddons.so.6" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/coreaddons/qmldir"
			grep -q -- '-flto=auto -ffat-lto-objects' build/build.ninja
			# The Python module loads and works.
			py="$(ls "$ROOT"/usr/lib/python3*/site-packages/KCoreAddons.*.so)"
			readelf -d "$py" | grep -q 'libKF6CoreAddons\.so\.6'
			readelf -d "$py" | grep -q 'libpyside6\.abi3\.so'
			PYTHONPATH="${py%/*}" LD_LIBRARY_PATH="$ROOT/usr/lib" QT_QPA_PLATFORM=offscreen python -c '
from PySide6.QtCore import QLocale
from KCoreAddons import KFormat
size = KFormat(QLocale.c()).formatByteSize(1024.0)
assert size == "1.0 KiB", size
'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KF6/KCoreAddons/kaboutdata.h"
			test -f "$ROOT/usr/lib/cmake/KF6CoreAddons/KF6CoreAddonsConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion KF6CoreAddons)" = "$VER"
			test -L "$ROOT/usr/lib/libKF6CoreAddons.so"
			test -f "$ROOT/usr/include/PySide6/KCoreAddons/kcoreaddons_python.h"
			test -f "$ROOT/usr/share/PySide6/typesystems/typesystem_kcoreaddons.xml"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
