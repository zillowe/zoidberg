export SRC='m17n-lib-1.8.7'
export VER='1.8.7'
#BLOCK
			test -f "$ROOT/usr/include/m17n.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion m17n-shell)" = "$VER"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" m17n-gui
		
