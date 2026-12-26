local version = ZOI.VERSION or "3.24.52"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash is GNOME's own checksum file
-- (gtk-3.24.52.sha256sum on download.gnome.org). GNOME publishes no
-- signature for it (Arch Linux builds the git tag, unsigned).
local sha256 = "80931fa472a77b9a164f6740e3c0b444fac6770054632d35a7ff9d679e5e7b9f"
local series = version:match("^(%d+%.%d+)")

-- GTK 3, as Arch Linux builds its gtk3 pkgbase: the Wayland, X11 and
-- Broadway backends, the CUPS and file print backends, cloud providers in
-- the file chooser (libcloudproviders), colour management (colord), search
-- through TinySPARQL (tracker3; Arch's patch, patches/, drops the dlopen of
-- the legacy Tracker), introspection data, the gtk-doc reference and the
-- manual pages, built with -DG_DISABLE_CAST_CHECKS as Arch. Arch's
-- settings.ini (Adwaita theme and icons, Adwaita Sans) is installed, and
-- Arch's pacman hooks are Zoi hooks (hooks/): the input method module
-- cache is refreshed when packages install modules, and removed with this
-- package. gtk-update-icon-cache is GTK 4's (@main/gnome/gtk4's
-- update-icon-cache sub-package), shared with GTK 3 as in Arch, so GTK 3's
-- own copy is not shipped.
-- Upstream's tests are built and run on an Xvfb display with a session bus
-- (Arch Linux runs none), without the suites upstream marks flaky or
-- failing and the reftests (pixel comparisons that depend on the fonts and
-- renderer at hand); test() also opens a window on the staged Broadway
-- backend.
-- Split as Arch Linux, with the development files apart:
--   main:  the libraries, typelibs, tools, broadwayd, the print backends
--          and the settings
--   dev:   headers, .so links, pkg-config files, GIRs and the Autoconf
--          macro
--   demos: gtk3-demo, gtk3-widget-factory and the other demos (Arch's
--          gtk3-demos)
--   docs:  the API reference (Arch's gtk3-docs)

metadata({
	name = "gtk3",
	repo = "main/gnome",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "GObject-based multi-platform GUI toolkit (version 3)",
	website = "https://www.gtk.org/",
	git = "https://gitlab.gnome.org/GNOME/gtk",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GTK Team",
		website = "https://www.gtk.org/",
	},
	sub_packages = { "main", "dev", "demos", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"broadwayd",
			"gtk-builder-tool",
			"gtk-encode-symbolic-svg",
			"gtk-launch",
			"gtk-query-immodules-3.0",
			"gtk-query-settings",
		},
		dev = {},
		demos = { "gtk3-demo", "gtk3-demo-application", "gtk3-icon-browser", "gtk3-widget-factory" },
		docs = {},
	},
	sub_provides = {
		main = { "libgailutil-3.so", "libgdk-3.so", "libgtk-3.so" },
		dev = {},
		demos = {},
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
			libs = { "libgtk-3.so.0", "libgdk-3.so.0", "libgailutil-3.so.0" },
			hints = { dnf = "gtk3", pacman = "gtk3", apt = "libgtk-3-0t64" },
		},
		dev = {
			hints = { dnf = "gtk3-devel", pacman = "gtk3", apt = "libgtk-3-dev" },
		},
	},
	tags = { "c", "library", "gui", "toolkit", "gtk", "gnome", "wayland", "x11" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gtk/" .. series .. "/gtk-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gtk/" .. series .. "/gtk-" .. version .. ".tar.xz",
			},
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- The manual pages.
					"zoi:@core/docbook-xsl",
					"zoi:@core/fontconfig",
					"zoi:@core/fribidi:dev",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/harfbuzz",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcomposite:dev",
					"zoi:@core/xorg/libxcursor:dev",
					"zoi:@core/xorg/libxdamage:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxfixes:dev",
					"zoi:@core/xorg/libxi:dev",
					"zoi:@core/xorg/libxinerama:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@core/xorg/libxrender:dev",
					"zoi:@core/zlib",
					"zoi:@main/at-spi2-core:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/colord:dev",
					"zoi:@main/cups:dev",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gnome/libcloudproviders:dev",
					"zoi:@main/gnome/tinysparql:dev",
					"zoi:@main/libepoxy",
					"zoi:@main/libglvnd",
					"zoi:@main/pango:dev",
					-- The theme's stylesheets.
					"zoi:@main/sassc",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/fontconfig",
					"zoi:@core/fribidi",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/harfbuzz",
					"zoi:@core/libxkbcommon",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxcomposite",
					"zoi:@core/xorg/libxcursor",
					"zoi:@core/xorg/libxdamage",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xorg/libxfixes",
					"zoi:@core/xorg/libxi",
					"zoi:@core/xorg/libxinerama",
					"zoi:@core/xorg/libxrandr",
					"zoi:@core/xorg/libxrender",
					"zoi:@core/zlib",
					"zoi:@main/at-spi2-core",
					"zoi:@main/cairo",
					"zoi:@main/colord:libs",
					"zoi:@main/cups:libs",
					"zoi:@main/dconf",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/fonts/adwaita-fonts",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/gnome/adwaita-icon-theme",
					"zoi:@main/gnome/gtk4:update-icon-cache",
					"zoi:@main/gnome/libcloudproviders",
					"zoi:@main/gnome/tinysparql",
					"zoi:@main/iso-codes",
					"zoi:@main/libepoxy",
					"zoi:@main/libglvnd",
					"zoi:@main/librsvg",
					"zoi:@main/pango",
					"zoi:@main/shared-mime-info",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/at-spi2-core:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/pango:dev",
					-- Its .pc files require these.
					"zoi:@core/xorg/libxcomposite:dev",
					"zoi:@core/xorg/libxcursor:dev",
					"zoi:@core/xorg/libxdamage:dev",
					"zoi:@core/xorg/libxfixes:dev",
					"zoi:@core/xorg/libxi:dev",
					"zoi:@core/xorg/libxinerama:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@main/gnome/libcloudproviders:dev",
				},
			},
			demos = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/harfbuzz",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@main/at-spi2-core",
					"zoi:@main/cairo",
					"zoi:@main/dconf",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/libepoxy",
					"zoi:@main/pango",
				},
			},
			docs = {},
		},
	},
	test = {
		required = {
			-- upstream's tests' session bus and display
			"zoi:@core/dbus",
			"zoi:@main/xorg/xvfb",
		},
	},
})

local src = "gtk-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgailutil-3.so",
	"usr/lib/libgdk-3.so",
	"usr/lib/libgtk-3.so",
	"usr/lib/pkgconfig",
	"usr/share/aclocal",
	"usr/share/gir-1.0",
}
local demos_files = {
	"usr/bin/gtk3-*",
	"usr/share/applications/gtk3-*.desktop",
	"usr/share/glib-2.0/schemas/org.gtk.Demo.gschema.xml",
	"usr/share/glib-2.0/schemas/org.gtk.exampleapp.gschema.xml",
	"usr/share/icons/hicolor/*/apps/gtk3-*",
	"usr/share/man/man1/gtk3-*",
}
local docs_files = { "usr/share/gtk-doc" }

function prepare()
	once.run("prepared", function()
		sh.run([[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-Allow-disabling-legacy-Tracker-search.patch"
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0002-testsuite-Focus-the-window-of-the-tree-test.patch"
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run([[export CFLAGS="${CFLAGS:-} -DG_DISABLE_CAST_CHECKS"
			meson setup "$SRC" build \
				--prefix=/usr --libdir=lib --libexecdir=lib --sbindir=bin \
				--buildtype=plain --auto-features=enabled --wrap-mode=nodownload \
				-Db_pie=true \
				-Dbroadway_backend=true \
				-Dcloudproviders=true \
				-Dcolord=yes \
				-Dgtk_doc=true \
				-Dintrospection=true \
				-Dman=true \
				-Dtracker=false \
				-Dtracker3=true \
				-Dtests=true \
				-Dinstalled_tests=false
		]], { SRC = src })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	-- Built by GTK 4, shared with GTK 3 (as Arch Linux).
	files.remove({ "usr/bin/gtk-update-icon-cache", "usr/share/man/man1/gtk-update-icon-cache.1*" })
	if sub == "main" then
		files.remove(dev_files)
		files.remove(demos_files)
		files.remove(docs_files)
		-- Arch Linux's defaults.
		sh.run([[
			install -Dm644 /dev/stdin "$ROOT/usr/share/gtk-3.0/settings.ini" <<'END'
[Settings]
gtk-icon-theme-name = Adwaita
gtk-theme-name = Adwaita
gtk-font-name = Adwaita Sans 11
END
		]])
		for _, hook in ipairs({ "gtk-query-immodules-3.0", "gtk-remove-immodules-cache" }) do
			zcp("${pkgluadir}/hooks/" .. hook .. ".hook.yaml", "${pkgstore}/hooks/" .. hook .. ".hook.yaml")
		end
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "demos" then
		files.keep(demos_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests; then the staged libraries: a window with a
		-- label and a button is shown on a Broadway display served by the
		-- staged broadwayd, and its widget tree is checked; then the print
		-- backends, the TinySPARQL search engine and the tools.
		main = [[
			# gdk-pixbuf tells image formats by the MIME database; an install
			# hook makes it, which does not run here.
			PKGSYSTEM_ENABLE_FSYNC=0 update-mime-database /usr/share/mime
			# The icon theme test wants SVG icons, which gdk-pixbuf reads
			# with librsvg's loader or glycin.
			skip=
			printf '<svg xmlns="http://www.w3.org/2000/svg" width="8" height="8"/>' > svg-test.svg
			gdk-pixbuf-csource svg-test.svg > svg-test.h || skip='--exclude icontheme'
			echo "Left out for want of SVG: ${skip:-nothing}"
			GTK_A11Y=none NO_AT_BRIDGE=1 dbus-run-session xvfb-run -a -s '-screen 0 1024x768x24 -noreset' \
				meson test -C build --print-errorlogs --timeout-multiplier 4 \
					--no-suite flaky --no-suite failing --no-suite reftest $skip
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			for l in gtk-3 gdk-3 gailutil-3; do test -e "$ROOT/usr/lib/lib$l.so.0"; done
			test -s "$ROOT/usr/lib/girepository-1.0/Gtk-3.0.typelib"
			test -e "$ROOT/usr/lib/gtk-3.0/3.0.0/printbackends/libprintbackend-cups.so"
			test -e "$ROOT/usr/lib/gtk-3.0/3.0.0/printbackends/libprintbackend-file.so"
			readelf -d "$ROOT/usr/lib/libgtk-3.so.0" | grep -q 'libtinysparql-3.0'
			readelf -d "$ROOT/usr/lib/libgtk-3.so.0" | grep -q 'libcloudproviders'
			grep -q 'Adwaita Sans' "$ROOT/usr/share/gtk-3.0/settings.ini"
			test ! -e "$ROOT/usr/bin/gtk-update-icon-cache"
			ls "$ROOT"/usr/share/man/man1/gtk-builder-tool.1* >/dev/null
			cat > gtk3-test.c <<'EOF'
#include <gtk/gtk.h>
#include <string.h>
static gboolean quit(gpointer data) { gtk_main_quit(); return G_SOURCE_REMOVE; }
int main(int argc, char **argv) {
	if (!gtk_init_check(&argc, &argv)) return 1;
	if (strcmp(G_OBJECT_TYPE_NAME(gdk_display_get_default()), "GdkBroadwayDisplay") != 0) return 2;
	GtkWidget *w = gtk_window_new(GTK_WINDOW_TOPLEVEL);
	GtkWidget *box = gtk_box_new(GTK_ORIENTATION_VERTICAL, 4);
	GtkWidget *label = gtk_label_new("Zoi");
	gtk_container_add(GTK_CONTAINER(box), label);
	gtk_container_add(GTK_CONTAINER(box), gtk_button_new_with_label("OK"));
	gtk_container_add(GTK_CONTAINER(w), box);
	gtk_widget_show_all(w);
	g_timeout_add(200, quit, NULL);
	gtk_main();
	if (!gtk_widget_get_mapped(label)) return 3;
	if (strcmp(gtk_label_get_text(GTK_LABEL(label)), "Zoi") != 0) return 4;
	GList *c = gtk_container_get_children(GTK_CONTAINER(box));
	if (g_list_length(c) != 2) return 5;
	g_list_free(c);
	return 0;
}
EOF
			cc -o gtk3-test gtk3-test.c -Ibuild -Ibuild/gtk -Ibuild/gdk -I"$SRC" -I"$SRC/gdk" -I"$SRC/gtk" \
				-L"$ROOT/usr/lib" -l:libgtk-3.so.0 -l:libgdk-3.so.0 \
				$(pkg-config --cflags --libs pango cairo gdk-pixbuf-2.0 atk gio-2.0)
			export XDG_RUNTIME_DIR="$PWD/broadway-run"
			mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			"$ROOT/usr/bin/broadwayd" :7 & bpid=$!
			trap 'kill $bpid 2>/dev/null' EXIT
			sleep 1
			GDK_BACKEND=broadway BROADWAY_DISPLAY=:7 ./gtk3-test
			cat > gtk3-test.ui <<'EOF'
<interface><object class="GtkWindow"><child><object class="GtkLabel"><property name="label">Zoi</property></object></child></object></interface>
EOF
			GDK_BACKEND=broadway BROADWAY_DISPLAY=:7 "$ROOT/usr/bin/gtk-builder-tool" validate gtk3-test.ui
		]],
		dev = [[
			test -f "$ROOT/usr/include/gtk-3.0/gtk/gtk.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gtk+-3.0)" = "$VER"
			pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --variable=targets gtk+-3.0 | grep -q wayland
			test -s "$ROOT/usr/share/gir-1.0/Gtk-3.0.gir"
		]],
		demos = [[test -x "$ROOT/usr/bin/gtk3-demo" && test -x "$ROOT/usr/bin/gtk3-widget-factory"]],
		docs = [[test -s "$ROOT/usr/share/gtk-doc/html/gtk3/index.html"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
