export VER='4.8.4'
export SRC='gtksourceview-4.8.4'
#BLOCK
			test -f "$ROOT/usr/include/gtksourceview-4/gtksourceview/gtksource.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gtksourceview-4)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/GtkSource-4.gir"
			test -f "$ROOT/usr/share/vala/vapi/gtksourceview-4.vapi"
		
