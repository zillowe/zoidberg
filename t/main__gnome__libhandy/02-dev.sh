export VER='1.8.3'
export SRC='libhandy-1.8.3'
#BLOCK
			test -f "$ROOT/usr/include/libhandy-1/handy.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libhandy-1)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Handy-1.gir"
			test -f "$ROOT/usr/share/vala/vapi/libhandy-1.vapi"
		
