local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"b72fc3a2907d6d2d7fee6baaadd7fce0281a60eae967cdd49d9738f807f1ae795add78baa9b959075e7e60b04ded5ea4c28cb3b2cf7adfed3db0c8182748a4d5"
-- Plasma's release managers, as Arch Linux lists them. Arch Linux also
-- lists David Edmundson's key, bound with SHA-1 self-signatures, and Marco
-- Martin's DSA-1024 key, which Zoi rejects; the releases are signed by
-- the keys below.
local signing_keys = {
	"E0A3EB202F8E57528E13E72FD7574483BB57B18D", -- Jonathan Esk-Riddell
	"58743C0A93487794BC44ECE873C3D7758E7A544A", -- Bhushan Shah
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-3-Clause",
	"CC0-1.0",
	"GPL-2.0-or-later",
	"LGPL-2.1-or-later",
}

-- libkscreen, KDE's screen configuration library (KWin's Wayland backend),
-- the kscreen-doctor tool and the backend launcher, as Arch Linux builds
-- it.
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.
--   main: the libraries, tool, plugins and data
--   dev:  the headers, .so links, CMake package and pkg-config file

metadata({
	name = "libkscreen",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "KDE screen management software",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/libkscreen",
	license = "BSD-3-Clause AND CC0-1.0 AND GPL-2.0-or-later AND LGPL-2.1-or-later",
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
		main = { "kscreen-doctor" },
		dev = {},
	},
	sub_provides = {
		main = { "libKF6Screen.so", "libKF6ScreenDpms.so" },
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
			libs = { "libKF6Screen.so.8" },
			hints = { dnf = "libkscreen", pacman = "libkscreen" },
		},
	},
	tags = { "kde", "plasma", "qt", "display", "wayland", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/libkscreen-"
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
					"zoi:@core/wayland",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/plasma-wayland-protocols",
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
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libxcb",
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/libkscreen",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "libkscreen-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKF6Screen.so",
	"usr/lib/libKF6ScreenDpms.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DKDE_INSTALL_LIBEXECDIR=lib",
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

	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libKF6Screen.so.8"
			test -e "$ROOT/usr/lib/libKF6ScreenDpms.so.8"
			test -x "$ROOT/usr/bin/kscreen-doctor"
			test ! -e "$ROOT/usr/lib/libKF6Screen.so"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -d "$ROOT/usr/include/KF6"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KF6Screen/KF6ScreenConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libKF6Screen.so"
			test -L "$ROOT/usr/lib/libKF6ScreenDpms.so"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion KF6Screen)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
