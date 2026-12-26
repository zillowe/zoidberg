export VER='1.8.3'
export SRC='libhandy-1.8.3'
#BLOCK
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
		
