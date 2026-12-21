local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"6f61a41b5c6770e88c1014c8eb4a97439020027288028c0a98ac397401be33bcfb9ef8e7b17931d01746626bd1e4f74ade7d1178094f41eb28d444b34054fa3b"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}

-- As Arch Linux builds it. Upstream's tests run in test() (Arch Linux does not
-- run them).
--   main: the library, tools and translations
--   dev:  headers, .so links and the CMake package

metadata({
	name = "solid",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Hardware integration and detection",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/solid",
	license = "BSD-3-Clause AND CC0-1.0 AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only",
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
		main = { "solid-hardware6" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libKF6Solid.so",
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
			libs = { "libKF6Solid.so.6" },
			hints = { dnf = "kf6-solid", pacman = "solid" },
		},
	},
	tags = { "kde", "frameworks", "qt6", "hardware", "udev" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/solid-"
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
					"zoi:@core/bison",
					"zoi:@core/cmake",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd:libs",
					"zoi:@core/util-linux:libs",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/libimobiledevice:dev",
					"zoi:@main/libplist:dev",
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
					"zoi:@core/systemd:libs",
					"zoi:@core/util-linux:libs",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/libimobiledevice",
					"zoi:@main/libplist",
					-- storage devices, over D-Bus
					"zoi:@main/udisks2",
					-- power devices, over D-Bus
					"zoi:@main/upower",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/solid",
				},
			},
		},
	},
})

local src = "solid-" .. version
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
	zlicense(src .. "/LICENSES/LGPL-2.1-only.txt")
	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-3.0-only.txt")
	zlicense(src .. "/LICENSES/LicenseRef-KDE-Accepted-LGPL.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			# Upstream's tests, as Alpine Linux runs them: solidmttest is
			# broken.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			ctest --test-dir build --output-on-failure -j"$(nproc)" -E 'solidmttest'
			# The staged files.
			test -e "$ROOT/usr/lib/libKF6Solid.so.6"
			readelf -d "$ROOT/usr/lib/libKF6Solid.so.6" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/solid-hardware6"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KF6/Solid/solid/battery.h"
			test -f "$ROOT/usr/lib/cmake/KF6Solid/KF6SolidConfig.cmake"
			test -L "$ROOT/usr/lib/libKF6Solid.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
