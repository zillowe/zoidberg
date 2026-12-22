local version = ZOI.VERSION or "0.8.9"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Alpine Linux's APKBUILD and
-- Fedora's sources file (sha512). GNOME publishes no signature for it
-- (Arch Linux builds the signed git tag, which needs a checkout).
local sha512 =
	"c418ff854751c9fe3390948fcd09a2ab93183cf42dd067b8e190cd0ef72e0785d65861ed3d3e58ff9347b07eb69718c818b2c986f8c622a7cf065a1d6aab1ff6"
local series = version:match("^(%d+%.%d+)")

-- Desktop notifications, as Arch Linux builds it: libnotify with
-- notify-send and its manual page, the introspection data, the API
-- reference (gi-docgen) and the DocBook specification (xmlto). Used by both
-- desktops' applications, so it lives in main. Upstream's tests run
-- against python-dbusmock's notification daemon on a session bus, the
-- graphical ones (GTK 4) under Xvfb, as Arch Linux's check(); test() also
-- builds a notification with the staged library.
-- Split into main (the library, typelib and notify-send), dev (headers,
-- .so link, pkg-config file and GIR) and docs (Arch's libnotify-docs).

-- First build: while true, the build goes without @main/gnome/gtk4
-- (every upstream test program links it, so upstream's tests are not
-- built or run, -Dtests=false; test() still checks the staged library).
-- GTK 4 needs this package through its dependencies, a cycle among
-- packages never published before.
-- The dependencies only the full build has are wrapped in
-- full_build_only(...), last in their lists. Set false after the first
-- publish (history rewrite second pass).
local first_build = false

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

metadata({
	name = "libnotify",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Library for sending desktop notifications",
	website = "https://gitlab.gnome.org/GNOME/libnotify",
	git = "https://gitlab.gnome.org/GNOME/libnotify",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Christian Hammond, Marco Trevisan and the libnotify contributors",
		website = "https://gitlab.gnome.org/GNOME/libnotify",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "notify-send" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libnotify.so" },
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
			libs = { "libnotify.so.4" },
			commands = { "notify-send" },
			hints = { dnf = "libnotify", pacman = "libnotify", apt = "libnotify4" },
		},
	},
	tags = { "c", "library", "notifications", "desktop", "dbus" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/libnotify/" .. series .. "/libnotify-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/libnotify/" .. series .. "/libnotify-" .. version .. ".tar.xz",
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
					-- The manual page and the specification.
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/gi-docgen",
					-- upstream's tests, which configure looks for (Arch
					-- Linux's checkdepends): dbus-run-session,
					-- python-dbusmock's mock daemon and xvfb-run (and GTK 4,
					-- last)
					"zoi:@core/dbus",
					"zoi:@main/python/dbus-python",
					"zoi:@main/python/pygobject",
					"zoi:@main/python/python-dbusmock",
					"zoi:@main/xorg/xvfb",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/xmlto",
					"zoi:@main/gdk-pixbuf2:dev",
					-- upstream's test programs
					full_build_only("zoi:@main/gnome/gtk4:dev"),
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/gdk-pixbuf2",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/libnotify",
				},
			},
			docs = {},
		},
	},
})

local src = "libnotify-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libnotify.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			first_build and "-Dtests=false" or "-Dtests=true",
			"-Dintrospection=enabled",
			"-Dman=true",
			"-Dgtk_doc=true",
			"-Ddocbook_docs=enabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/share/doc" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/doc" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check(); meson wraps them in
		-- xvfb-run, dbus-run-session and the mock daemon); then the staged
		-- library initialises and builds a notification (no notification
		-- server is needed for that), and notify-send starts. The first
		-- build has no upstream tests (they need GTK 4).
		main = [[
			if [ "$FIRST_BUILD" = 0 ]; then
				meson test -C build --print-errorlogs
			fi
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libnotify.so.4"
			test -s "$ROOT/usr/lib/girepository-1.0/Notify-0.7.typelib"
			ls "$ROOT"/usr/share/man/man1/notify-send.1* >/dev/null
			cat > notify-test.c <<'EOF'
#include <libnotify/notify.h>
#include <string.h>
int main(void) {
	if (!notify_init("zoi-test") || !notify_is_initted()) return 1;
	if (strcmp(notify_get_app_name(), "zoi-test") != 0) return 2;
	NotifyNotification *n = notify_notification_new("Zoi", "test", "dialog-information");
	notify_notification_set_urgency(n, NOTIFY_URGENCY_LOW);
	notify_notification_set_hint(n, "transient", g_variant_new_boolean(TRUE));
	g_object_unref(n);
	notify_uninit();
	return 0;
}
EOF
			cc -o notify-test notify-test.c -I"$SRC" -Ibuild -Lbuild/libnotify -lnotify \
				$(pkg-config --cflags --libs gdk-pixbuf-2.0 gio-2.0)
			./notify-test
			"$ROOT/usr/bin/notify-send" --help | grep -q -- '--urgency'
		]],
		dev = [[
			test -f "$ROOT/usr/include/libnotify/notify.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libnotify)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Notify-0.7.gir"
		]],
		docs = [[ls "$ROOT"/usr/share/doc/*/index.html >/dev/null]],
	}
	if checks[sub] then
		sh.run(checks[sub], {
			SRC = src,
			VER = version,
			FIRST_BUILD = first_build and "1" or "0",
		})
	end
	return true
end
