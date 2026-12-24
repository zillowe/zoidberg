local version = ZOI.VERSION or "3.40.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Alpine Linux's APKBUILD
-- (sha512). GNOME publishes no signature for it.
local sha512 =
	"6b018f882e9d155a4b2256c0b4c72743f971c8d730a53f16faa240d01e14051f5b6ce04e355dcc78e1679579fb091facaa06acdda6297c5b8efc642c42bb7b4e"
local series = version:match("^(%d+%.%d+)")

-- The user interface designer for GTK 3 applications: the glade
-- application, glade-previewer, the libgladeui-2 library other widget
-- libraries install catalogs for (libhandy), and the GJS, Python and
-- WebKit2GTK (webkit2gtk-4.1) widget catalogs, with its manual pages, Yelp
-- help and the API reference (-Dgtk_doc=true), as Arch Linux builds it;
-- upstream's tests run in test() as Arch runs them (a session bus and
-- Xvfb). Glade's last release is 3.40.0 (upstream archived the project).
-- Differences from Arch Linux: the 3.40.0 release instead of Arch's
-- snapshot of later commits and its patches on them (a D-Bus service file,
-- the window icon name, window raising and sizing fixes); as Arch, the
-- WebKit2GTK catalog is built against webkit2gtk-4.1 (Arch's sed of
-- meson.build).
-- Split into main (the programs, library, modules, catalogs and data;
-- Arch's glade), dev (headers, .so link, pkg-config file and GIR) and docs
-- (the libgladeui API reference).

metadata({
	name = "glade",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "User interface builder for GTK 3 applications",
	website = "https://glade.gnome.org/",
	git = "https://gitlab.gnome.org/Archive/glade",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Glade contributors",
		website = "https://glade.gnome.org/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "glade", "glade-previewer" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgladeui-2.so" },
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
			commands = { "glade" },
			libs = { "libgladeui-2.so.13" },
			hints = { dnf = "glade", pacman = "glade", apt = "glade" },
		},
	},
	tags = { "c", "gtk", "gnome", "ui-designer", "devel", "app" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/glade/" .. series .. "/glade-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/glade/" .. series .. "/glade-" .. version .. ".tar.xz",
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
					"zoi:@core/docbook/xsl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/itstool",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/gnome/gjs:dev",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gnome/webkitgtk:gtk3-dev",
					"zoi:@main/python/pygobject",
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
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/libxml2",
					"zoi:@main/cairo",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/pango",
				},
				optional = {
					"zoi:@main/gnome/gjs:for the GJS (JavaScript) widget module",
					"zoi:@main/python/pygobject:for the Python widget module",
					"zoi:@main/gnome/webkitgtk:gtk3:for the WebKit2GTK catalog",
				},
			},
			dev = {
				required = {
					"zoi:@core/libxml2",
					"zoi:@main/gnome/glade",
					"zoi:@main/gnome/gtk3:dev",
				},
			},
			docs = {},
		},
	},
	test = {
		required = {
			-- As Arch Linux's check(): a session bus and an X server.
			"zoi:@core/dbus",
			"zoi:@main/xorg/xvfb",
		},
	},
})

local src = "glade-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgladeui-2.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}
local docs_files = { "usr/share/gtk-doc" }

function prepare()
	once.run("prepared", function()
		-- As Arch Linux: the WebKit2GTK catalog against webkit2gtk-4.1
		-- (libsoup 3), the API @main/gnome/webkitgtk builds for GTK 3.
		sh.run([[
			sed -i 's/webkit2gtk-4.0/webkit2gtk-4.1/' "$SRC/meson.build"
			grep -q "dependency('webkit2gtk-4.1'" "$SRC/meson.build"
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dgtk_doc=true",
			"-Dgjs=enabled",
			"-Dpython=enabled",
			"-Dwebkit2gtk=enabled",
		})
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
		-- Upstream's tests, as Arch Linux runs them; then the staged
		-- programs, library and catalogs.
		main = [[
			# create-widgets makes GTK's file and colour choosers, which read
			# their settings: an install hook compiles the schemas, and hooks
			# do not run here.
			glib-compile-schemas /usr/share/glib-2.0/schemas
			dbus-run-session xvfb-run -a -s '-nolisten local' \
				meson test -C build --print-errorlogs
			test -x "$ROOT/usr/bin/glade"
			test -x "$ROOT/usr/bin/glade-previewer"
			readelf -d "$(ls "$ROOT"/usr/lib/libgladeui-2.so.?? | head -n1)" | grep -q 'libgtk-3'
			test -s "$ROOT/usr/lib/girepository-1.0/Gladeui-2.0.typelib"
			for c in gtk+ webkit2gtk; do
				test -f "$ROOT/usr/share/glade/catalogs/$c.xml"
			done
			for m in gladegtk gladegjs gladepython gladewebkit2gtk; do
				ls "$ROOT"/usr/lib/glade/modules/lib$m.so >/dev/null
			done
			ls "$ROOT"/usr/share/man/man1/glade.1* >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/libgladeui-2.0/gladeui/glade.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gladeui-2.0)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Gladeui-2.0.gir"
		]],
		docs = [[ls -d "$ROOT"/usr/share/gtk-doc/html/gladeui* >/dev/null]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
