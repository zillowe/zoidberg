local version = ZOI.VERSION or "51.3"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature for
-- it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"76a8c3b1ad95f625db9613ac7c3eaebf39970c1e9f9fc707e325dfc2069fa19450ee90d6b875bcd940ea673fc4aa6322fb0cf078c8c5e62f8d56a0581ae29b6c"
local series = version:match("^(%d+)")

-- GNOME Web (Epiphany), as Arch Linux builds epiphany: WebKitGTK 6.0
-- with its web process extension, GCR 4 for certificates, libsecret
-- passwords, Firefox Sync (nettle and hogweed), web apps through the portal
-- (libportal), the GNOME Shell search provider and web app provider, the man
-- page (rst2man) and the user help. Upstream's unit tests open WebKit views
-- under Xvfb on a session bus, as Arch Linux's check() (without its Hspell
-- and Voikko spell-checker providers, not packaged); test() also checks the
-- staged files.

local sources = {
	{
		url = {
			"https://download.gnome.org/sources/epiphany/" .. series .. "/epiphany-" .. version .. ".tar.xz",
			"https://ftp.gnome.org/pub/GNOME/sources/epiphany/" .. series .. "/epiphany-" .. version .. ".tar.xz",
		},
		sha512 = sha512,
	},
}

metadata({
	name = "epiphany",
	repo = "main/gnome",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A GNOME web browser based on the WebKit rendering engine",
	website = "https://apps.gnome.org/Epiphany/",
	git = "https://gitlab.gnome.org/GNOME/epiphany",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Michael Catanzaro and the GNOME Web contributors",
		website = "https://gitlab.gnome.org/GNOME/epiphany",
	},
	bins = { "epiphany" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "epiphany", pacman = "epiphany", apt = "epiphany" },
	},
	tags = { "c", "gtk", "webkit", "browser", "desktop", "gnome" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gmp",
					"zoi:@core/gobject-introspection",
					"zoi:@core/itstool",
					"zoi:@core/json-glib:dev",
					"zoi:@core/libarchive",
					"zoi:@core/libpwquality",
					"zoi:@core/libsecret",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/nettle",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python/docutils",
					"zoi:@core/sqlite",
					"zoi:@main/appstream",
					"zoi:@main/cairo:dev",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gnome/blueprint-compiler",
					"zoi:@main/gnome/gcr-4:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gnome/webkitgtk:dev",
					"zoi:@main/gsettings-desktop-schemas:dev",
					"zoi:@main/gstreamer:dev",
					"zoi:@main/iso-codes",
					"zoi:@main/libportal:dev",
					"zoi:@main/libportal:gtk4",
					"zoi:@main/libsoup3:dev",
					"zoi:@main/startup-notification",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@main/dconf",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/gnome/libadwaita",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gmp",
			"zoi:@core/json-glib",
			"zoi:@core/libarchive",
			"zoi:@core/libpwquality",
			"zoi:@core/libsecret",
			"zoi:@core/libxml2",
			"zoi:@core/nettle",
			"zoi:@core/sqlite",
			"zoi:@main/cairo",
			"zoi:@main/gdk-pixbuf2",
			"zoi:@main/gnome/gcr-4",
			"zoi:@main/gnome/webkitgtk",
			"zoi:@main/gsettings-desktop-schemas",
			"zoi:@main/gstreamer",
			"zoi:@main/iso-codes",
			"zoi:@main/libportal",
			"zoi:@main/libportal:gtk4",
			"zoi:@main/libsoup3",
			"zoi:@main/pango",
		},
	},
	test = {
		required = {
			-- upstream's unit tests (Arch Linux's checkdepends)
			"zoi:@core/dbus",
			"zoi:@core/glibc:locales",
			"zoi:@main/aspell",
			"zoi:@main/hunspell",
			"zoi:@main/nuspell",
			"zoi:@main/xdg-desktop-portal-gtk",
			"zoi:@main/xorg/xvfb",
		},
	},
})

local src = "epiphany-" .. version

function build()
	once.run("built", function()
		-- Builds run as root, who may create the directories that this test
		-- expects to be refused; its other cases still run.
		sh.run(
			[[
			t="$SRC/tests/ephy-file-helpers-test.c"
			sed -i -e 's/^#include <glib\.h>$/#include <unistd.h>\n&/' \
				-e 's/^    test = dir_tests\[i\];$/&\n    if (geteuid () == 0 \&\& !test.can_create)\n      continue;/' "$t"
			grep -q '^#include <unistd.h>$' "$t"
			grep -q 'geteuid () == 0 && !test.can_create' "$t"
		]],
			{ SRC = src }
		)
		meson.setup(src, "build", {
			"-Dunit_tests=enabled",
			"-Dman-pages=enabled",
			"-Dgranite=disabled",
		})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's unit tests, as Arch Linux's check().
	sh.run([[
		export XDG_RUNTIME_DIR="$PWD/runtime-dir"
		mkdir -p -m 700 "$XDG_RUNTIME_DIR"
		export LC_COLLATE=en_US.UTF-8 LIBGL_ALWAYS_SOFTWARE=1
		export WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1
		xvfb-run -a -s '-nolisten local' dbus-run-session \
			meson test -C build --print-errorlogs
	]])
	sh.run(
		[[
		bin="$ROOT/usr/bin/epiphany"
		test -x "$bin"
		readelf -d "$ROOT/usr/lib/epiphany/libephymain.so" | grep -q 'libwebkitgtk-6.0'
		ls "$ROOT"/usr/lib/epiphany/web-process-extensions/libephywebprocessextension.so >/dev/null
		test -x "$ROOT/usr/lib/epiphany-search-provider"
		test -x "$ROOT/usr/lib/epiphany-webapp-provider"
		test -f "$ROOT/usr/share/man/man1/epiphany.1"
		desktop-file-validate "$ROOT/usr/share/applications/org.gnome.Epiphany.desktop"
		appstreamcli validate --no-net --explain "$ROOT/usr/share/metainfo/org.gnome.Epiphany.metainfo.xml"
		glib-compile-schemas --strict --dry-run "$ROOT/usr/share/glib-2.0/schemas"
		test -f "$ROOT/usr/share/help/C/epiphany/index.page"
	]]
	)
	return true
end
