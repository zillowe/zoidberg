local version = ZOI.VERSION or "1.17"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the release tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Arch Linux builds the same archive (sha256 only).
-- Upstream signs nothing.
local sha512 =
	"8d44be27e9724d60aa5fc2dfabf578c71fdb9f8cca5711ac765d5211c5fd28bef435e0534d6bd0921ac4e111b6c33924504a8393b8d6ca09d25d74ec26f3a9e1"

-- The Qt 6 client library of the accounts-sso online accounts database
-- (over @main/libaccounts-glib), as Arch Linux builds it: qmake, without
-- the tests (they need a systemd user session; Alpine Linux does not run
-- them either) and without the documentation (Arch Linux deletes it; here
-- doc/doc.pri, which runs Doxygen at install time, is not included).
--   main: libaccounts-qt6
--   dev:  the headers, .so link, pkg-config file and CMake package

metadata({
	name = "libaccounts-qt",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Qt-based client library for accessing the online accounts database",
	website = "https://gitlab.com/accounts-sso/libaccounts-qt",
	git = "https://gitlab.com/accounts-sso/libaccounts-qt",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The accounts-sso contributors",
		website = "https://gitlab.com/accounts-sso",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libaccounts-qt6.so" },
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
			libs = { "libaccounts-qt6.so.1" },
			hints = { dnf = "libaccounts-qt6", pacman = "libaccounts-qt" },
		},
	},
	tags = { "qt", "qt6", "c++", "library", "accounts" },
	sources = {
		{
			url = "https://gitlab.com/accounts-sso/libaccounts-qt/-/archive/VERSION_"
				.. version
				.. "/libaccounts-qt-VERSION_"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/glib2:devel",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/libaccounts-glib:dev",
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
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/libaccounts-glib",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/libaccounts-qt",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/libaccounts-glib:dev",
				},
			},
		},
	},
})

local src = "libaccounts-qt-VERSION_" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libaccounts-qt6.so",
	"usr/lib/pkgconfig",
}

function prepare()
	-- As Arch Linux: no tests; and no documentation (see above).
	once.run("prepared", function()
		sh.run(
			[[
			sed -i 's|SUBDIRS  += Accounts tests|SUBDIRS += Accounts|' "$SRC/accounts-qt.pro"
			sed -i '/include( doc\/doc.pri )/d' "$SRC/accounts-qt.pro"
			grep -q '^SUBDIRS += Accounts$' "$SRC/accounts-qt.pro"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			qmake6 PREFIX=/usr LIBDIR=/usr/lib
			make -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[make -C "$SRC" INSTALL_ROOT="$ROOT" install]], { SRC = src })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libaccounts-qt6.so.1"
			readelf -d "$ROOT/usr/lib/libaccounts-qt6.so.1" | grep -q 'libaccounts-glib'
			readelf -d "$ROOT/usr/lib/libaccounts-qt6.so.1" | grep -q 'libQt6Core'
			test ! -e "$ROOT/usr/share/doc"
		]],
		dev = [[
			test -f "$ROOT/usr/include/accounts-qt6/Accounts/Manager"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion accounts-qt6)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/AccountsQt6/AccountsQt6Config.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
