export VER='0.14.0'
#BLOCK
			test -f "$ROOT/usr/include/malcontent-0/libmalcontent/malcontent.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion malcontent-0)" = "$VER"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion malcontent-ui-1)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Malcontent-0.gir"
		
