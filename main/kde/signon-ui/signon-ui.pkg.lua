local version = ZOI.VERSION or "0.17+eef943f"
local commit = "eef943f0edf3beee8ecb85d4a9dae3656002fc24"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the commit Arch Linux builds (the Qt 6 port after
-- 0.17, never tagged); the hash matches Alpine Linux's APKBUILD (sha512).
-- Upstream signs nothing.
local sha512 =
	"919df68ecc20e81a2591f4ab569d21213d052dd8a392d0fb58e892c19b94bafb5041995491b413212773dee9b58f34c1b26f6d37e6049fb8638a37e66c22c6d4"

-- The accounts-sso sign-on dialog: signond starts it over D-Bus to show
-- a provider's login page (Qt WebEngine) when an online account signs
-- in. As Arch Linux builds it (qmake, Qt 6, with libnotify and libproxy),
-- without the tests, which still need WebKit (Arch Linux and Alpine Linux
-- leave them out too); test() checks the staged program instead.

metadata({
	name = "signon-ui",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "UI component responsible for handling the user interactions which can happen during the login process of an online account",
	website = "https://gitlab.com/accounts-sso/signon-ui",
	git = "https://gitlab.com/accounts-sso/signon-ui",
	license = "GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The accounts-sso contributors",
		website = "https://gitlab.com/accounts-sso",
	},
	bins = { "signon-ui" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "signon-ui" },
		hints = { dnf = "signon-ui", pacman = "signon-ui" },
	},
	tags = { "qt", "qt6", "accounts", "authentication", "gui" },
	sources = {
		{
			url = "https://gitlab.com/accounts-sso/signon-ui/-/archive/" .. commit .. "/signon-ui-" .. commit .. ".tar.gz",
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
					"zoi:@main/kde/libaccounts-qt:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-webengine:dev",
					"zoi:@main/kde/signond:dev",
					"zoi:@main/libnotify:dev",
					"zoi:@main/libproxy:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@main/kde/libaccounts-qt",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-declarative",
			"zoi:@main/kde/qt6-webengine",
			"zoi:@main/kde/signond",
			"zoi:@main/libnotify",
			"zoi:@main/libproxy",
		},
	},
})

local src = "signon-ui-" .. commit

function prepare()
	-- As Arch Linux: the tests are not built.
	once.run("prepared", function()
		sh.run(
			[[
			sed -e 's|src \\|src|' -e '/tests/d' -i "$SRC/signon-ui.pro"
			! grep -q tests "$SRC/signon-ui.pro"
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

function package()
	sh.run([[make -C "$SRC" INSTALL_ROOT="$ROOT" install]], { SRC = src })
	zlicense(src .. "/COPYING")
end

function test()
	sh.run([[
		b="$ROOT/usr/bin/signon-ui"
		test -x "$b"
		readelf -d "$b" | grep -q 'libQt6WebEngineQuick'
		readelf -d "$b" | grep -q 'libproxy'
		readelf -d "$b" | grep -q 'libnotify'
		grep -q '/usr/bin/signon-ui' "$ROOT/usr/share/dbus-1/services/com.nokia.singlesignonui.service"
		test -f "$ROOT/usr/share/dbus-1/services/com.canonical.indicators.webcredentials.service"
		test -f "$ROOT/usr/share/applications/signon-ui.desktop"
	]])
	return true
end
