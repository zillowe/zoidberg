local version = ZOI.VERSION or "5.22.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash is GNOME's own checksum file
-- (gtksourceview-5.22.1.sha256sum on download.gnome.org). GNOME publishes
-- no signature for it (Arch Linux builds the git tag, unsigned).
local sha256 = "b06b636c44e6bd6381ba7f9f737953492b1ef493ab2b18985426192001bcc2b3"
local series = version:match("^(%d+%.%d+)")

-- The source code editing widget of GTK 4 (GNOME Text Editor, Builder,
-- libspelling), built as Arch Linux's gtksourceview5: the language
-- definitions and style schemes, sysprof marks, introspection data, the
-- Vala API and the API reference (gi-docgen).
-- Upstream's test suite runs on an Xvfb display with a session bus, as
-- Arch Linux's check(); test() also uses the staged language and style
-- scheme managers.
-- Split into main (the library, typelib, language specs and styles), dev
-- (headers, .so link, pkg-config file, GIR and vapi) and docs (Arch's
-- gtksourceview5-docs).

metadata({
	name = "gtksourceview5",
	repo = "main/gnome",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Text widget adding syntax highlighting and more to GTK 4",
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
		main = { "libgtksourceview-5.so" },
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
			libs = { "libgtksourceview-5.so.0" },
			hints = { dnf = "gtksourceview5", pacman = "gtksourceview5", apt = "libgtksourceview-5-0" },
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
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/libsysprof-capture",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pcre2",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					"zoi:@main/gnome/gtk4:dev",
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
					"zoi:@main/gnome/gtk4",
					"zoi:@main/graphene",
					"zoi:@main/pango",
				},
			},
			dev = {
				required = {
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/gtksourceview5",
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
	"usr/lib/libgtksourceview-5.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Ddocumentation=true",
			"-Dbuild-testsuite=true",
			"-Dinstall-tests=false",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[meson install -C build --no-rebuild --destdir "$ROOT"]])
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
		-- Upstream's test suite (Arch Linux's check()); then the staged
		-- library: languages are found and guessed from file names in the
		-- staged language specs, a buffer gets the C language, and the
		-- style schemes load.
		main = [[
			# Install hooks make the locales and the MIME database, which do
			# not run here: gtk_test_init() sets the locale en_US.UTF-8, and
			# the file loader tells compressed files by their type.
			localedef -i en_US -f UTF-8 en_US.UTF-8
			PKGSYSTEM_ENABLE_FSYNC=0 update-mime-database /usr/share/mime
			GTK_A11Y=none dbus-run-session xvfb-run -a -s '-nolisten local' \
				meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libgtksourceview-5.so.0"
			test -s "$ROOT/usr/lib/girepository-1.0/GtkSource-5.typelib"
			cat > gsv-test.c <<'EOF'
#include <gtksourceview/gtksource.h>
#include <string.h>
int main(int argc, char **argv) {
	gtk_source_init();
	GtkSourceLanguageManager *lm = gtk_source_language_manager_new();
	const char *const lpath[] = { argv[1], NULL };
	gtk_source_language_manager_set_search_path(lm, lpath);
	GtkSourceLanguage *c = gtk_source_language_manager_get_language(lm, "c");
	if (c == NULL) return 1;
	GtkSourceLanguage *py = gtk_source_language_manager_guess_language(lm, "zoi.py", NULL);
	if (py == NULL || strcmp(gtk_source_language_get_id(py), "python3") != 0) return 2;
	GtkSourceBuffer *b = gtk_source_buffer_new_with_language(c);
	gtk_text_buffer_set_text(GTK_TEXT_BUFFER(b), "int main(void) { return 0; }", -1);
	GtkSourceStyleSchemeManager *sm = gtk_source_style_scheme_manager_new();
	const char *const spath[] = { argv[2], NULL };
	gtk_source_style_scheme_manager_set_search_path(sm, spath);
	if (gtk_source_style_scheme_manager_get_scheme(sm, "Adwaita") == NULL) return 3;
	g_object_unref(b);
	return 0;
}
EOF
			cc -o gsv-test gsv-test.c -I"$SRC" -Ibuild -Ibuild/gtksourceview -L"$ROOT/usr/lib" -l:libgtksourceview-5.so.0 \
				$(pkg-config --cflags --libs gtk4)
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./gsv-test \
				"$ROOT/usr/share/gtksourceview-5/language-specs" "$ROOT/usr/share/gtksourceview-5/styles"
		]],
		dev = [[
			test -f "$ROOT/usr/include/gtksourceview-5/gtksourceview/gtksource.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gtksourceview-5)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/GtkSource-5.gir"
			test -f "$ROOT/usr/share/vala/vapi/gtksourceview-5.vapi"
		]],
		docs = [[ls "$ROOT"/usr/share/doc/*/index.html >/dev/null]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
