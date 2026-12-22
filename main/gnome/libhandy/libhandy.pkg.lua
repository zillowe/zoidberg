local version = ZOI.VERSION or "1.8.3"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"1e0ae363d2a4993c9667243715256b27cb0ecb898fa8f4ea1a914fbeb36c0a9c26447f8f13f92f5a855e45ada49f732adeb30b88d81f3ee5f984bca48db3ae65"
local series = version:match("^(%d+%.%d+)")

-- Adaptive widgets for GTK 3 applications (libadwaita's predecessor, still
-- used by GTK 3 applications such as Epiphany's older releases, Geary or
-- Phosh), built as Arch Linux's libhandy: introspection data, the Vala
-- API and the Glade catalog (-Dglade_catalog, with @main/gnome/glade).
-- Upstream's tests run on an Xvfb display with a session bus, as Arch
-- Linux's check(); test() also shows a HdyWindow on GTK's Broadway backend.
-- Split into main (the library and typelib), dev (headers, .so link,
-- pkg-config file, GIR and vapi) and glade (the Glade catalog and its
-- module, which links libgladeui; Arch Linux keeps them in libhandy).

metadata({
	name = "libhandy",
	repo = "main/gnome",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "GTK 3 adaptive widgets for mobile devices",
	website = "https://gitlab.gnome.org/GNOME/libhandy",
	git = "https://gitlab.gnome.org/GNOME/libhandy",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Adrien Plazas, Guido Günther, Alice Mikhaylenko and the libhandy contributors",
		website = "https://gitlab.gnome.org/GNOME/libhandy",
	},
	sub_packages = { "main", "dev", "glade" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		glade = {},
	},
	sub_provides = {
		main = { "libhandy-1.so" },
		dev = {},
		glade = {},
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
			libs = { "libhandy-1.so.0" },
			hints = { dnf = "libhandy", pacman = "libhandy", apt = "libhandy-1-0" },
		},
	},
	tags = { "c", "library", "gui", "gtk", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/libhandy/" .. series .. "/libhandy-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/libhandy/" .. series .. "/libhandy-" .. version .. ".tar.xz",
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
					"zoi:@core/fribidi:dev",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/libxml2",
					"zoi:@core/vala",
					"zoi:@main/gnome/glade:dev",
					"zoi:@main/gnome/gtk3:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/fribidi",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/at-spi2-core",
					"zoi:@main/cairo",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/pango",
				},
			},
			dev = {
				required = {
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gnome/libhandy",
				},
			},
			glade = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/gnome/glade",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/gnome/libhandy",
				},
			},
		},
	},
	test = {
		required = {
			-- broadwayd.
			"zoi:@main/gnome/gtk3",
			-- upstream's tests' session bus and display (Arch Linux's
			-- checkdepends)
			"zoi:@core/dbus",
			"zoi:@main/xorg/xvfb",
		},
	},
})

local src = "libhandy-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libhandy-1.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local glade_files = {
	"usr/lib/glade",
	"usr/share/glade",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dglade_catalog=enabled",
			"-Dgtk_doc=false",
			"-Dtests=true",
			"-Dexamples=false",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(glade_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "glade" then
		files.keep(glade_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check()); then the staged library:
		-- a HdyWindow with a header bar and a leaflet is shown on a
		-- Broadway display.
		main = [[
			dbus-run-session xvfb-run -a -s '-nolisten local' \
				meson test -C build --print-errorlogs
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libhandy-1.so.0"
			test -s "$ROOT/usr/lib/girepository-1.0/Handy-1.typelib"
			cat > hdy-test.c <<'EOF'
#include <handy.h>
static gboolean quit(gpointer data) { gtk_main_quit(); return G_SOURCE_REMOVE; }
int main(int argc, char **argv) {
	if (!gtk_init_check(&argc, &argv)) return 1;
	hdy_init();
	GtkWidget *w = hdy_window_new();
	GtkWidget *box = gtk_box_new(GTK_ORIENTATION_VERTICAL, 0);
	gtk_container_add(GTK_CONTAINER(box), hdy_header_bar_new());
	GtkWidget *leaflet = hdy_leaflet_new();
	gtk_container_add(GTK_CONTAINER(leaflet), gtk_label_new("Zoi"));
	gtk_container_add(GTK_CONTAINER(box), leaflet);
	gtk_container_add(GTK_CONTAINER(w), box);
	gtk_widget_show_all(w);
	g_timeout_add(200, quit, NULL);
	gtk_main();
	return gtk_widget_get_mapped(leaflet) ? 0 : 2;
}
EOF
			cc -o hdy-test hdy-test.c -I"$SRC/src" -Ibuild/src -L"$ROOT/usr/lib" -l:libhandy-1.so.0 \
				$(pkg-config --cflags --libs gtk+-3.0)
			export XDG_RUNTIME_DIR="$PWD/broadway-run"
			mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			broadwayd :9 & bpid=$!
			trap 'kill $bpid 2>/dev/null' EXIT
			sleep 1
			GDK_BACKEND=broadway BROADWAY_DISPLAY=:9 ./hdy-test
		]],
		dev = [[
			test -f "$ROOT/usr/include/libhandy-1/handy.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libhandy-1)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Handy-1.gir"
			test -f "$ROOT/usr/share/vala/vapi/libhandy-1.vapi"
		]],
		glade = [[
			xmllint --noout "$ROOT/usr/share/glade/catalogs/libhandy-1.xml"
			readelf -d "$ROOT/usr/lib/glade/modules/libglade-handy-1.so" | grep -q 'libgladeui-2'
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
