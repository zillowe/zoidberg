export VER='3.40.0'
#BLOCK
			test -f "$ROOT/usr/include/libgladeui-2.0/gladeui/glade.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gladeui-2.0)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Gladeui-2.0.gir"
		
