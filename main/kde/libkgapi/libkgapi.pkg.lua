local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"afaeae464c5f0265179b2815c2ac387ccd82818e73cf127f5363a048f55c938e12482893b953a83c19b59cebc03cc74726fbe2ec1a5c9f686e17907d4106f101"
-- KDE Gear's release managers (listed by Arch Linux), the copies
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-3-Clause",
	"CC0-1.0",
	"LGPL-2.1-only",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- Google services (Calendar, Contacts, Tasks, Drive, Blogger) for KDE PIM, and
-- the XOAUTH2 SASL plugin, as Arch Linux builds it. Upstream's tests run in
-- test() (Arch Linux does not run them).
--   main: the libraries and data
--   dev:  headers, .so links and the CMake package

metadata({
	name = "libkgapi",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A KDE-based library for accessing various Google services via their public API",
	website = "https://invent.kde.org/pim/libkgapi",
	git = "https://invent.kde.org/pim/libkgapi",
	license = "BSD-3-Clause AND CC0-1.0 AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-LGPL",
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
			"libKPim6GAPIBlogger.so",
			"libKPim6GAPICalendar.so",
			"libKPim6GAPICore.so",
			"libKPim6GAPIDrive.so",
			"libKPim6GAPILatitude.so",
			"libKPim6GAPIMaps.so",
			"libKPim6GAPIPeople.so",
			"libKPim6GAPITasks.so",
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
			libs = { "libKPim6GAPICore.so.6.9" },
			hints = { dnf = "libkgapi", pacman = "libkgapi" },
		},
	},
	tags = { "kde", "qt6", "pim", "google", "network", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/libkgapi-"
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
					"zoi:@main/kde/kcalendarcore:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kwallet:dev",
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
					"zoi:@main/kde/kcalendarcore",
					"zoi:@main/kde/kcontacts",
					"zoi:@main/kde/kwallet",
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kcalendarcore:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kwallet:dev",
					"zoi:@main/kde/libkgapi",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "libkgapi-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKPim6GAPIBlogger.so",
	"usr/lib/libKPim6GAPICalendar.so",
	"usr/lib/libKPim6GAPICore.so",
	"usr/lib/libKPim6GAPIDrive.so",
	"usr/lib/libKPim6GAPILatitude.so",
	"usr/lib/libKPim6GAPIMaps.so",
	"usr/lib/libKPim6GAPIPeople.so",
	"usr/lib/libKPim6GAPITasks.so",
}

function build()
	once.run("built", function()
		-- The tests look for their data next to their sources, by __FILE__,
		-- which the build's -ffile-prefix-map changes: not for them.
		sh.run(
			[[
			t="$PWD/$SRC/autotests"
			CXXFLAGS="${CXXFLAGS:-} -fmacro-prefix-map=$t=$t" \
				cmake -S "$SRC" -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib \
				-DCMAKE_BUILD_TYPE=None -DBUILD_TESTING=ON
		]],
			{ SRC = src }
		)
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
			# Upstream's tests, as Alpine Linux runs them, without the calendar
			# event tests (they compare time zone names), on Qt's offscreen
			# platform with a private home and runtime directory.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			rm -rf "$HOME" "$XDG_RUNTIME_DIR" && mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			# The Akonadi tests against a private MariaDB or PostgreSQL server
			# are left out (those servers are not build dependencies).
			ctest --test-dir build --output-on-failure -j"$(nproc)" -E 'calendar-(event*job|calendardeletejobtest|eventdeletejobtest)|akonadi-(mysql|pgsql)-'
			# The staged files.
			test -e "$ROOT/usr/lib/libKPim6GAPIBlogger.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6GAPICalendar.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6GAPICore.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6GAPIDrive.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6GAPILatitude.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6GAPIMaps.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6GAPIPeople.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6GAPITasks.so.6.9"
			readelf -d "$ROOT/usr/lib/libKPim6GAPICore.so.6.9" | grep -q 'libQt6Core\.so\.6'
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKPim6GAPIBlogger.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KPim6/KGAPI/kgapi/account.h"
			test -f "$ROOT/usr/lib/cmake/KPim6GAPI/KPim6GAPIConfig.cmake"
			test -L "$ROOT/usr/lib/libKPim6GAPIBlogger.so"
			test -L "$ROOT/usr/lib/libKPim6GAPICalendar.so"
			test -L "$ROOT/usr/lib/libKPim6GAPICore.so"
			test -L "$ROOT/usr/lib/libKPim6GAPIDrive.so"
			test -L "$ROOT/usr/lib/libKPim6GAPILatitude.so"
			test -L "$ROOT/usr/lib/libKPim6GAPIMaps.so"
			test -L "$ROOT/usr/lib/libKPim6GAPIPeople.so"
			test -L "$ROOT/usr/lib/libKPim6GAPITasks.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
