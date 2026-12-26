export VER='4.8.4'
export SRC='gtksourceview-4.8.4'
#BLOCK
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
	GtkSourceLanguage *py = gtk_source_language_manager_guess_language(lm, "zoi.py", NULL);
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
		
