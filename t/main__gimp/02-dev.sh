export VER='3.2.8'
#BLOCK
			test -f "$ROOT/usr/include/gimp-3.0/libgimp/gimp.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gimp-3.0)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Gimp-3.0.gir"
			ls "$ROOT"/usr/share/vala/vapi/gimp-3*.vapi >/dev/null
		
