local version = ZOI.VERSION or "18.10.20180917"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Debian's repacked tarball of the last upstream (Launchpad bzr) snapshot,
-- as Arch Linux builds it; the hash matches Arch Linux's PKGBUILD
-- (sha512). patches/ holds Arch Linux's gtk-doc fix, whose sha512 matches
-- the PKGBUILD too. The tarball is not signed.
local snapshot = version .. "~bzr492"
local sha512 =
	"d69b723015015ea454e681fa6b91a922b6809756979b576554f48bd955768bd082882d76b832af21a66d6a231e04ff01f0febfd9f36231b9dc385fc15a5db089"

-- Menus passed over D-Bus (the StatusNotifier and application menus IBus,
-- @main/ibus, exports), as Arch Linux builds it: the GLib and GTK 3
-- libraries with their introspection data, Vala bindings and gtk-doc API
-- references, without the dumper, the tests or the static libraries.
-- Only the library and documentation directories are installed, as in
-- Arch Linux (the test tools are not). Split (Arch's package names in
-- brackets):
--   main: libdbusmenu-glib and its typelib [libdbusmenu-glib]
--   gtk3: libdbusmenu-gtk3 and its typelib [libdbusmenu-gtk3]
--   dev:  headers, .so links, pkg-config files, GIRs and Vala bindings of
--         both (Arch keeps them in each library's package)
--   docs: both API references (Arch keeps them in each package)

metadata({
	name = "libdbusmenu",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for passing menus over DBus",
	website = "https://launchpad.net/libdbusmenu",
	git = "https://code.launchpad.net/libdbusmenu",
	license = "LGPL-2.1-only OR LGPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Canonical Ltd.",
		website = "https://launchpad.net/libdbusmenu",
	},
	sub_packages = { "main", "gtk3", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		gtk3 = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libdbusmenu-glib.so" },
		gtk3 = { "libdbusmenu-gtk3.so" },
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
			libs = { "libdbusmenu-glib.so.4" },
			hints = { dnf = "libdbusmenu", pacman = "libdbusmenu-glib", apt = "libdbusmenu-glib4" },
		},
		gtk3 = {
			libs = { "libdbusmenu-gtk3.so.4" },
			hints = { dnf = "libdbusmenu-gtk3", pacman = "libdbusmenu-gtk3", apt = "libdbusmenu-gtk3-4" },
		},
	},
	tags = { "c", "library", "dbus", "menu", "desktop" },
	sources = {
		{
			url = "https://deb.debian.org/debian/pool/main/libd/libdbusmenu/libdbusmenu_"
				.. snapshot
				.. "+repack1.orig.tar.xz",
			name = "libdbusmenu-" .. version .. "-repack1.orig.tar.xz",
			sha512 = sha512,
		},
		{ path = "patches/libdbusmenu-gtk-doc-1-32.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/intltool",
					"zoi:@core/json-glib:dev",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					"zoi:@main/gnome/gtk3:dev",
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
				},
			},
			gtk3 = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/at-spi2-core",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/libdbusmenu",
					"zoi:@main/pango",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/libdbusmenu",
					"zoi:@main/libdbusmenu:gtk3",
				},
			},
			docs = {},
		},
	},
})

local src = "libdbusmenu-" .. snapshot
local gtk3_files = {
	"usr/lib/libdbusmenu-gtk3.so.*",
	"usr/lib/girepository-1.0/DbusmenuGtk3-0.4.typelib",
}
local dev_files = {
	"usr/include",
	"usr/lib/libdbusmenu-glib.so",
	"usr/lib/libdbusmenu-gtk3.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local docs_files = { "usr/share/gtk-doc" }

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i ../libdbusmenu-gtk-doc-1-32.patch
			autoreconf -fiv
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		-- As Arch Linux: the valgrind test helpers stay out.
		sh.run(
			[[
			export HAVE_VALGRIND_TRUE='#' HAVE_VALGRIND_FALSE=''
			cd "$SRC"
			./configure --prefix=/usr --sysconfdir=/etc --localstatedir=/var \
				--disable-dumper --disable-static --disable-tests \
				--with-gtk=3 --enable-gtk-doc
		]],
			{ SRC = src }
		)
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- As Arch Linux: the libraries and their references only.
	sh.run(
		[[
		cd "$SRC"
		for d in libdbusmenu-glib libdbusmenu-gtk docs/libdbusmenu-glib docs/libdbusmenu-gtk; do
			make -j1 -C "$d" DESTDIR="$ROOT" install
		done
	]],
		{ SRC = src }
	)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.remove(gtk3_files)
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "gtk3" then
		files.keep(gtk3_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING.2.1")
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- A menu built and serialised with the staged library.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -s "$ROOT/usr/lib/girepository-1.0/Dbusmenu-0.4.typelib"
			cat > dbusmenu-test.c <<'EOF'
#include <libdbusmenu-glib/menuitem.h>
#include <string.h>
int main(void) {
	DbusmenuMenuitem *root = dbusmenu_menuitem_new();
	DbusmenuMenuitem *item = dbusmenu_menuitem_new();
	dbusmenu_menuitem_property_set(item, DBUSMENU_MENUITEM_PROP_LABEL, "Zoi");
	dbusmenu_menuitem_child_append(root, item);
	if (g_list_length(dbusmenu_menuitem_get_children(root)) != 1) return 1;
	if (strcmp(dbusmenu_menuitem_property_get(item, DBUSMENU_MENUITEM_PROP_LABEL), "Zoi") != 0) return 2;
	g_object_unref(root);
	return 0;
}
EOF
			cc -o dbusmenu-test dbusmenu-test.c -I"$ROOT/usr/include/libdbusmenu-glib-0.4" \
				-L"$ROOT/usr/lib" -l:libdbusmenu-glib.so.4 $(pkg-config --cflags --libs gobject-2.0)
			./dbusmenu-test
		]],
		gtk3 = [[
			test -e "$ROOT/usr/lib/libdbusmenu-gtk3.so.4"
			readelf -d "$ROOT/usr/lib/libdbusmenu-gtk3.so.4" | grep -q 'libgtk-3'
			test -s "$ROOT/usr/lib/girepository-1.0/DbusmenuGtk3-0.4.typelib"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libdbusmenu-glib-0.4/libdbusmenu-glib/menuitem.h"
			test -f "$ROOT/usr/include/libdbusmenu-gtk3-0.4/libdbusmenu-gtk/menu.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" dbusmenu-glib-0.4
			test -s "$ROOT/usr/share/vala/vapi/Dbusmenu-0.4.vapi"
		]],
		docs = [[
			test -s "$ROOT/usr/share/gtk-doc/html/libdbusmenu-glib/index.html"
			test -s "$ROOT/usr/share/gtk-doc/html/libdbusmenu-gtk/index.html"
		]],
	}
	sh.run(checks[sub])
	return true
end
