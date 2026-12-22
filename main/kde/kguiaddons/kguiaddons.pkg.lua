local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"a0592bf085315b012c7c9f064323f5cec1db1658a5714e8bb8d9321d95599473f75f9976728ca4cc7ab575a3c81e4495c2cbb4b084d57cd8c41ff196c9ce928f"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}

-- As Arch Linux builds it, with the Python bindings (PySide6). Upstream's
-- tests run in test() (Arch Linux does not run them).
--   main: the library, QML modules, tools and the Python module
--   dev:  headers, .so links, the CMake package, pkg-config files and Qt
--         metatypes

metadata({
	name = "kguiaddons",
	repo = "main/kde",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Addons to QtGui",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/kguiaddons",
	license = "BSD-2-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-3.0-only",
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
		main = { "kde-geo-uri-handler" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libKF6GuiAddons.so",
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
			libs = { "libKF6GuiAddons.so.6" },
			hints = { dnf = "kf6-kguiaddons", pacman = "kguiaddons" },
		},
	},
	tags = { "kde", "frameworks", "qt6", "gui" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/kguiaddons-"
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
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/plasma-wayland-protocols",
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
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11",
					"zoi:@main/kde/qt6-base",
				},
				optional = {
					"zoi:@main/kde/pyside6: Python bindings",
					"zoi:@main/kde/qt6-declarative: QML bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kguiaddons",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "kguiaddons-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
	"usr/lib/libKF6*.so",
	"usr/lib/qt6/metatypes",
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
	zlicense(src .. "/LICENSES/CC0-1.0.txt")
	zlicense(src .. "/LICENSES/GPL-2.0-only.txt")
	zlicense(src .. "/LICENSES/GPL-2.0-or-later.txt")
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
			# Upstream's tests, offscreen, as Alpine Linux runs them.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			ctest --test-dir build --output-on-failure -j"$(nproc)"
			# The staged files.
			test -e "$ROOT/usr/lib/libKF6GuiAddons.so.6"
			readelf -d "$ROOT/usr/lib/libKF6GuiAddons.so.6" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/kde-geo-uri-handler"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/guiaddons/qmldir"
			# The Python module.
			py="$(ls "$ROOT"/usr/lib/python3*/site-packages/KGuiAddons.*.so)"
			readelf -d "$py" | grep -q 'libKF6GuiAddons\.so\.6'
			readelf -d "$py" | grep -q 'libpyside6\.abi3\.so'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KF6/KGuiAddons/kcolorcollection.h"
			test -f "$ROOT/usr/lib/cmake/KF6GuiAddons/KF6GuiAddonsConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion KF6GuiAddons)" = "$VER"
			test -L "$ROOT/usr/lib/libKF6GuiAddons.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
