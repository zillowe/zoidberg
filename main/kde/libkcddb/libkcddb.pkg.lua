local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"b7b56ad015e8bb3885cb70e62c1c1b5cb912b2a09538bac1293aa83b568e5492166dce3291e8d15c64293a0761bc51c8eb8a7d889148b710312e494da2d1208b"
-- KDE Gear's release managers (listed by Arch Linux), the copies
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"LICENSES/BSD-3-Clause.txt",
	"LICENSES/CC0-1.0.txt",
	"LICENSES/GFDL-1.2-or-later.txt",
	"LICENSES/GPL-2.0-or-later.txt",
	"LICENSES/LGPL-2.0-or-later.txt",
}

-- libkcddb, KDE's CDDB/freedb and MusicBrainz (libmusicbrainz5) CD lookup
-- library and its settings module, as Arch Linux builds it. Upstream's tests
-- are not built: they look discs up on the network; test() checks the staged
-- files.
--   main: the library, plugins and data
--   dev:  headers, .so links, the CMake package and qmake modules

metadata({
	name = "libkcddb",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "KDE CDDB library",
	website = "https://invent.kde.org/multimedia/libkcddb",
	git = "https://invent.kde.org/multimedia/libkcddb",
	license = "BSD-3-Clause AND CC0-1.0 AND GFDL-1.2-or-later AND GPL-2.0-or-later AND LGPL-2.0-or-later",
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
			"libKCddb6.so",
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
			libs = { "libKCddb6.so.5" },
			hints = { dnf = "libkcddb", pacman = "libkcddb" },
		},
	},
	tags = { "kde", "qt6", "audio-cd", "cddb", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/libkcddb-"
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
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/solid:dev",
					"zoi:@main/libmusicbrainz5:dev",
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
					"zoi:@main/kde/kcmutils",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/solid",
					"zoi:@main/libmusicbrainz5",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/libkcddb",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/solid:dev",
					"zoi:@main/libmusicbrainz5:dev",
				},
			},
		},
	},
})

local src = "libkcddb-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/qt6/mkspecs",
	"usr/lib/libKCddb6.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DBUILD_TESTING=OFF" })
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
		zlicense(src .. "/" .. l)
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libKCddb6.so.5"
			readelf -d "$ROOT/usr/lib/libKCddb6.so.5" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/plugins/plasma/kcms/systemsettings_qwidgets/kcm_cddb.so"
			test -f "$ROOT/usr/share/applications/kcm_cddb.desktop"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKCddb6.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KCddb6/kcddb/categories.h"
			test -f "$ROOT/usr/lib/cmake/KCddb6/KCddb6Config.cmake"
			# Upstream gives the library its own version: 5.1.0.
			grep -q '5\.1\.0' "$ROOT/usr/lib/cmake/KCddb6/KCddb6ConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libKCddb6.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
