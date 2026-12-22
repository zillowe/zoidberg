local version = ZOI.VERSION or "1.27"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the release tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Arch Linux builds the same archive (sha256 only).
-- Upstream signs nothing.
local sha512 =
	"cdccc1b72c894c8db95d409624afbfc77818536caa2c0c916e8802f4c3763aab9fe98c9153b00d2559d2382f248727251a65b1ad2baef28d4d0d1016fb88ccfe"

-- The accounts-sso online accounts database (GLib), as Arch Linux builds
-- it: the library, ag-tool and ag-backup, the introspection data, the
-- Vala bindings and the gtk-doc API reference. It is the base of KDE's
-- online accounts (@main/kde/libaccounts-qt, kaccounts-integration), so
-- it lives in main. The PyGObject override stays off (upstream's
-- default, as in Arch Linux). Upstream registers its test suite only when
-- dbus-test-runner is installed (not packaged; Arch Linux ignores the
-- result), so test() runs ag-tool against an empty database instead.
--   main: the library, tools, typelib and data (D-Bus interface, DTDs,
--         gettext ITS rules)
--   dev:  the headers, .so link, pkg-config file, GIR and Vala API
--   docs: the API reference

metadata({
	name = "libaccounts-glib",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Glib-based client library for accessing the online accounts database",
	website = "https://gitlab.com/accounts-sso/libaccounts-glib",
	git = "https://gitlab.com/accounts-sso/libaccounts-glib",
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
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "ag-backup", "ag-tool" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libaccounts-glib.so" },
		dev = {},
		docs = {},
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
			libs = { "libaccounts-glib.so.0" },
			hints = { dnf = "libaccounts-glib", pacman = "libaccounts-glib", apt = "libaccounts-glib0" },
		},
	},
	tags = { "c", "library", "accounts", "glib" },
	sources = {
		{
			url = "https://gitlab.com/accounts-sso/libaccounts-glib/-/archive/VERSION_"
				.. version
				.. "/libaccounts-glib-VERSION_"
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
					-- The test suite's build dependency (tests/meson.build).
					"zoi:@core/check",
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/sqlite",
					"zoi:@core/vala",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libxml2",
					"zoi:@core/sqlite",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/libaccounts-glib",
				},
			},
			docs = {},
		},
	},
})

local src = "libaccounts-glib-VERSION_" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libaccounts-glib.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local docs_files = { "usr/share/gtk-doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", {})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- ag-tool creates an empty accounts database in a private directory
		-- and lists it (nothing).
		main = [[
			test -e "$ROOT/usr/lib/libaccounts-glib.so.0"
			test -s "$ROOT/usr/lib/girepository-1.0/Accounts-1.0.typelib"
			test -f "$ROOT/usr/share/xml/accounts/schema/dtd/accounts-provider.dtd"
			test -f "$ROOT/usr/share/gettext/its/accounts-provider.its"
			test -x "$ROOT/usr/bin/ag-backup"
			rm -rf ag-test && mkdir -p ag-test
			ACCOUNTS="$PWD/ag-test" LD_LIBRARY_PATH="$ROOT/usr/lib" \
				dbus-run-session -- "$ROOT/usr/bin/ag-tool" list-accounts
			test -s ag-test/accounts.db
		]],
		dev = [[
			test -f "$ROOT/usr/include/libaccounts-glib/ag-manager.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libaccounts-glib)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Accounts-1.0.gir"
			test -s "$ROOT/usr/share/vala/vapi/libaccounts-glib.vapi"
		]],
		docs = [[test -s "$ROOT/usr/share/gtk-doc/html/libaccounts-glib/index.html"]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
