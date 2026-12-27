local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"ce696c0ffbcc3f8f3a92dd0ff182bacda5e8a7e360a446d96af39ffce0d41e204eef6d8d1ff25968812cd0111a95e9e2cbfd8ff26df7259e2345b613b75fcbf6"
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
	"LICENSES/GPL-2.0-or-later.txt",
}

-- libkmahjongg, the library, tile sets and backgrounds of KMahjongg and
-- KShisen, as Arch Linux builds it. svgcleaner (Arch Linux's make dependency,
-- which only shrinks the installed SVGs) is not packaged; without it upstream
-- installs them as they are. Upstream's tests are not built: Arch Linux builds
-- without them; test() checks the staged files.
--   main: the library and data
--   dev:  headers, .so links and the CMake package

metadata({
	name = "libkmahjongg",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Common code, backgrounds and tile sets for games using Mahjongg tiles",
	website = "https://invent.kde.org/games/libkmahjongg",
	git = "https://invent.kde.org/games/libkmahjongg",
	license = "BSD-3-Clause AND CC0-1.0 AND GPL-2.0-or-later",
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
			"libKMahjongg6.so",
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
			libs = { "libKMahjongg6.so.6" },
			hints = { dnf = "libkmahjongg", pacman = "libkmahjongg" },
		},
	},
	tags = { "kde", "qt6", "game", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/libkmahjongg-"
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
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6-svg:dev",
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
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kconfigwidgets",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6-svg",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/libkmahjongg",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6-svg:dev",
				},
			},
		},
	},
})

local src = "libkmahjongg-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKMahjongg6.so",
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
			test -e "$ROOT/usr/lib/libKMahjongg6.so.6"
			readelf -d "$ROOT/usr/lib/libKMahjongg6.so.6" | grep -q 'libQt6Core\.so\.6'
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKMahjongg6.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KMahjongg6/kmahjonggbackground.h"
			test -f "$ROOT/usr/lib/cmake/KMahjongglib6/KMahjongglib6Config.cmake"
			# The library's own version: 6.0. and 261200 for 26.12.0.
			patch="$(printf '%s%s%02d' $(echo "$VER" | tr . ' '))"
			grep -qF "\"6.0.$patch\"" "$ROOT/usr/lib/cmake/KMahjongglib6/KMahjongglib6ConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libKMahjongg6.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
