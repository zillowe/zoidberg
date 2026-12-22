local version = ZOI.VERSION or "0.25+fab6988"
local commit = "fab698862466994a8fdc9aa335c87b4f05430ce6"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the commit Arch Linux builds (0.25 plus the Qt 6
-- port, never tagged); the hash matches Alpine Linux's APKBUILD and
-- Fedora's sources file (sha512). Upstream signs nothing.
local sha512 =
	"2e921bd31b1e58d78f0aaa5ff4a8c7ca78661d64f88a75e9c769c0d850e4ba87a8064a2c2bdfe7acc347ac7ed6cd82991290222374e1a74a78fae4e6f2cdf49e"

-- The OAuth 1 and 2 authentication plugin for @main/kde/signond, as Arch
-- Linux builds it (qmake, Qt 6; the tests are built but not installed,
-- the example is not built). KAccounts' online account providers log in
-- through it. Upstream's tests run in test(), as Alpine Linux's check()
-- runs them.
--   main: the plugin
--   dev:  the data headers and pkg-config file

metadata({
	name = "signon-plugin-oauth2",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "OAuth 2 plugin for signon",
	website = "https://gitlab.com/accounts-sso/signon-plugin-oauth2",
	git = "https://gitlab.com/accounts-sso/signon-plugin-oauth2",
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
		main = {},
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
			files = { "/usr/lib/signon/liboauth2plugin.so" },
			hints = { dnf = "signon-plugin-oauth2", pacman = "signon-plugin-oauth2" },
		},
	},
	tags = { "qt", "qt6", "accounts", "authentication", "oauth", "plugin" },
	sources = {
		{
			url = "https://gitlab.com/accounts-sso/signon-plugin-oauth2/-/archive/"
				.. commit
				.. "/signon-plugin-oauth2-"
				.. commit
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
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/signond:dev",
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
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/signond",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/signon-plugin-oauth2",
					"zoi:@main/kde/signond:dev",
				},
			},
		},
	},
})

local src = "signon-plugin-oauth2-" .. commit
local dev_files = {
	"usr/include",
	"usr/lib/pkgconfig",
}

function prepare()
	-- As Arch Linux: the tests and example are not installed.
	once.run("prepared", function()
		sh.run(
			[[
			echo 'INSTALLS =' >> "$SRC/tests/tests.pro"
			echo 'INSTALLS =' >> "$SRC/example/example.pro"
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
		-- Upstream's tests (as Alpine Linux's check()), then the staged
		-- plugin.
		main = [[
			QT_QPA_PLATFORM=offscreen make -C "$SRC" check
			p="$ROOT/usr/lib/signon/liboauth2plugin.so"
			test -f "$p"
			readelf -d "$p" | grep -q 'libQt6Network'
			readelf -d "$p" | grep -q 'libsignon-plugins'
			test ! -e "$ROOT/usr/bin"
		]],
		dev = [[
			test -f "$ROOT/usr/include/signon-plugins/oauth2data.h"
			test -f "$ROOT/usr/include/signon-plugins/oauth1data.h"
			pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --exists signon-oauth2plugin
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
