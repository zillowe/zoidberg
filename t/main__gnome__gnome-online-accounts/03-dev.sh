export VER='3.58.1'
#BLOCK
			test -f "$ROOT/usr/include/goa-1.0/goa/goa.h"
			test -f "$ROOT/usr/lib/goa-1.0/include/goaconfig.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion goa-1.0)" = "$VER"
		
