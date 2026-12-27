local version = ZOI.VERSION or "4.8.4"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash is GNOME's own checksum file
-- (gtksourceview-4.8.4.sha256sum on download.gnome.org). GNOME publishes
-- no signature for it (Arch Linux builds the git tag, unsigned).
local sha256 = "7ec9d18fb283d1f84a3a3eff3b7a72b09a10c9c006597b3fbabbb5958420a87d"
local series = version:match("^(%d+%.%d+)")

-- The source code editing widget of GTK 3 (API 4: Inkscape's XML and CSS
-- editors, gedit-era applications), built as Arch Linux's gtksourceview4:
-- the language definitions and style schemes, the Glade catalog,
-- introspection data, the Vala API and the gtk-doc API reference.
-- Upstream's test suite runs on an Xvfb display with a session bus, as
-- Arch Linux's check(); test() also uses the staged language and style
-- scheme managers.
-- Split into main (the library, typelib, language specs, styles and Glade
-- catalog), dev (headers, .so link, pkg-config file, GIR and vapi) and
-- docs (the API reference; Arch keeps it in the one package).

metadata({
	name = "gtksourceview4",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Text widget adding syntax highlighting and more to GTK 3",
	website = "https://gitlab.gnome.org/GNOME/gtksourceview",
	git = "https://gitlab.gnome.org/GNOME/gtksourceview",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Christian Hergert and the GtkSourceView contributors",
		website = "https://gitlab.gnome.org/GNOME/gtksourceview",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgtksourceview-4.so" },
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
			libs = { "libgtksourceview-4.so.0" },
			hints = { dnf = "gtksourceview4", pacman = "gtksourceview4", apt = "libgtksourceview-4-0" },
		},
	},
	tags = { "c", "library", "gtk", "editor", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gtksourceview/" .. series .. "/gtksourceview-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gtksourceview/"
					.. series
					.. "/gtksourceview-"
					.. version
					.. ".tar.xz",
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
					"zoi:@core/fontconfig",
					"zoi:@core/fribidi:dev",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pcre2",
					"zoi:@core/pkgconf",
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
					"zoi:@core/fontconfig",
					"zoi:@core/fribidi",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/libxml2",
					"zoi:@core/pcre2",
					"zoi:@main/cairo",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/at-spi2-core",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/pango",
				},
			},
			dev = {
				required = {
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gnome/gtksourceview4",
				},
			},
			docs = {},
		},
	},
	test = {
		required = {
			-- the test suite's session bus and display (Arch Linux's checkdepends)
			"zoi:@core/dbus",
			"zoi:@main/xorg/xvfb",
		},
	},
})

local src = "gtksourceview-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgtksourceview-4.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dglade_catalog=true",
			"-Dgtk_doc=true",
			"-Dinstall_tests=false",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[meson install -C build --no-rebuild --destdir "$ROOT"]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/share/gtk-doc" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/gtk-doc" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's test suite (Arch Linux's check()); then the staged
		-- library: languages are found and guessed from file names in the
		-- staged language specs, a buffer gets the C language, and the
		-- style schemes load. The Python 2 language matches *.py too and
		-- wins without a content type; *.pyi is Python 3's alone.
		main = [[
			dbus-run-session xvfb-run -a -s '-nolisten local' \
				meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libgtksourceview-4.so.0"
			test -s "$ROOT/usr/share/glade/catalogs/gtksourceview.xml"
			test -s "$ROOT/usr/lib/girepository-1.0/GtkSource-4.typelib"
			cat > gsv-test.c <<'EOF'
#include <gtksourceview/gtksource.h>
#include <string.h>
int main(int argc, char **argv) {
	gtk_source_init();
	GtkSourceLanguageManager *lm = gtk_source_language_manager_new();
	const char *lpath[] = { argv[1], NULL };
	gtk_source_language_manager_set_search_path(lm, (char **)lpath);
	GtkSourceLanguage *c = gtk_source_language_manager_get_language(lm, "c");
	if (c == NULL) return 1;
	GtkSourceLanguage *py = gtk_source_language_manager_guess_language(lm, "zoi.pyi", NULL);
	if (py == NULL || strcmp(gtk_source_language_get_id(py), "python3") != 0) return 2;
	GtkSourceBuffer *b = gtk_source_buffer_new_with_language(c);
	gtk_text_buffer_set_text(GTK_TEXT_BUFFER(b), "int main(void) { return 0; }", -1);
	GtkSourceStyleSchemeManager *sm = gtk_source_style_scheme_manager_new();
	const char *spath[] = { argv[2], NULL };
	gtk_source_style_scheme_manager_set_search_path(sm, (char **)spath);
	if (gtk_source_style_scheme_manager_get_scheme(sm, "classic") == NULL) return 3;
	g_object_unref(b);
	return 0;
}
EOF
			cc -o gsv-test gsv-test.c -I"$SRC" -Ibuild -Ibuild/gtksourceview -L"$ROOT/usr/lib" -l:libgtksourceview-4.so.0 \
				$(pkg-config --cflags --libs gtk+-3.0 libxml-2.0)
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./gsv-test \
				"$ROOT/usr/share/gtksourceview-4/language-specs" "$ROOT/usr/share/gtksourceview-4/styles"
		]],
		dev = [[
			test -f "$ROOT/usr/include/gtksourceview-4/gtksourceview/gtksource.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gtksourceview-4)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/GtkSource-4.gir"
			test -f "$ROOT/usr/share/vala/vapi/gtksourceview-4.vapi"
		]],
		docs = [[test -s "$ROOT/usr/share/gtk-doc/html/gtksourceview-4.0/index.html"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
