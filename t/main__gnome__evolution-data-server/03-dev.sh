export VER='3.62.2'
#BLOCK
			test -f "$ROOT/usr/include/evolution-data-server/libedataserver/libedataserver.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libedataserver-1.2)" = "$VER"
		
