local version = ZOI.VERSION or "3.58.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the git tag: its SSH signature is not checked
-- either).
local sha512 =
	"4d466a14086ec199b5693727c29e8c159e85eef9949c2b30f5680c25b791653b1c468aedfd3176662dc934927d35df5f1e0c2ae8d6ec37d7d9515bbb8ca2ea15"
local series = version:match("^(%d+%.%d+)")

-- GNOME's single sign-on framework (GNOME Online Accounts): the goa-daemon
-- with the Google, Microsoft 365, Exchange, Nextcloud/ownCloud, WebDAV,
-- IMAP/SMTP and Kerberos (Fedora excluded, as upstream's default)
-- providers, the GTK 4/libadwaita account dialogs, Kerberos ticket
-- handling (krb5, keyutils), certificate prompts (GCR 4), introspection
-- data, the Vala API, the API reference (gi-docgen) and the manual pages;
-- upstream's tests run in test() as Arch Linux runs them. GOA's own Google
-- and Microsoft client IDs are upstream's defaults, as in Arch.
-- Split as Arch Linux's gnome-online-accounts pkgbase, with the
-- development files apart:
--   main:   goa-daemon, goa-identity-service, libgoa-backend-1.0, the
--           providers' data, D-Bus service and manual page
--   libgoa: the libgoa-1.0 client library and its typelib (Arch's libgoa)
--   dev:    headers, .so links, pkg-config files, GIRs and vapis
--   docs:   the API reference (Arch's libgoa-docs)

metadata({
	name = "gnome-online-accounts",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Single sign-on framework for GNOME",
	website = "https://gitlab.gnome.org/GNOME/gnome-online-accounts/-/wikis/home",
	git = "https://gitlab.gnome.org/GNOME/gnome-online-accounts",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Zeuthen, Debarshi Ray, Andy Holmes and the GNOME Online Accounts contributors",
		website = "https://gitlab.gnome.org/GNOME/gnome-online-accounts",
	},
	sub_packages = { "main", "libgoa", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		libgoa = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgoa-backend-1.0.so" },
		libgoa = { "libgoa-1.0.so" },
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
			hints = { dnf = "gnome-online-accounts", pacman = "gnome-online-accounts", apt = "gnome-online-accounts" },
		},
		libgoa = {
			libs = { "libgoa-1.0.so.0" },
			hints = { dnf = "gnome-online-accounts-libs", pacman = "libgoa", apt = "libgoa-1.0-0b" },
		},
	},
	tags = { "c", "daemon", "library", "accounts", "oauth", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gnome-online-accounts/"
					.. series
					.. "/gnome-online-accounts-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gnome-online-accounts/"
					.. series
					.. "/gnome-online-accounts-"
					.. version
					.. ".tar.xz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/docbook/xsl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/json-glib:dev",
					"zoi:@core/keyutils",
					"zoi:@core/krb5",
					"zoi:@core/libsecret",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					"zoi:@main/gnome/gcr-4:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gnome/librest:dev",
					"zoi:@main/libsoup3:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/json-glib",
					"zoi:@core/keyutils",
					"zoi:@core/krb5",
					"zoi:@core/libsecret",
					"zoi:@core/libxml2",
					"zoi:@main/dconf",
					"zoi:@main/gnome/gcr-4",
					"zoi:@main/gnome/gnome-online-accounts:libgoa",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/libadwaita",
					"zoi:@main/gnome/librest",
					"zoi:@main/libsoup3",
				},
			},
			libgoa = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gnome/gnome-online-accounts",
					"zoi:@main/gnome/gnome-online-accounts:libgoa",
				},
			},
			docs = {},
		},
	},
})

local src = "gnome-online-accounts-" .. version
local libgoa_files = {
	"usr/lib/libgoa-1.0.so.*",
	"usr/lib/girepository-1.0/Goa-1.0.typelib",
}
local dev_files = {
	"usr/include",
	"usr/lib/goa-1.0/include",
	"usr/lib/libgoa-1.0.so",
	"usr/lib/libgoa-backend-1.0.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local docs_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Ddocumentation=true", "-Dman=true", "-Dfedora=false" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(libgoa_files)
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "libgoa" then
		files.keep(libgoa_files)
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
		-- Upstream's tests, as Arch Linux runs them; then the staged
		-- daemon, backend library and D-Bus service.
		main = [[
			meson test -C build --print-errorlogs
			test -x "$ROOT/usr/lib/goa-daemon"
			ls "$ROOT"/usr/lib/libgoa-backend-1.0.so.* >/dev/null
			grep -q '^Exec=/usr/lib/goa-daemon' "$ROOT/usr/share/dbus-1/services/org.gnome.OnlineAccounts.service"
			ls "$ROOT"/usr/share/man/man*/goa-daemon.* >/dev/null
		]],
		libgoa = [[
			test -e "$ROOT/usr/lib/libgoa-1.0.so.0"
			test -s "$ROOT/usr/lib/girepository-1.0/Goa-1.0.typelib"
		]],
		dev = [[
			test -f "$ROOT/usr/include/goa-1.0/goa/goa.h"
			test -f "$ROOT/usr/lib/goa-1.0/include/goaconfig.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion goa-1.0)" = "$VER"
		]],
		docs = [[ls "$ROOT"/usr/share/doc/gnome-online-accounts/Goa-1.0/index.html >/dev/null]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
