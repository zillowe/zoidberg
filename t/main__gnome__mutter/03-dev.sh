export MAJOR='51'
export VER='51.2'
#BLOCK
			test -f "$ROOT/usr/include/mutter-$MAJOR/meta/meta-plugin.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libmutter-$MAJOR)" = "$VER"
			test -s "$ROOT/usr/lib/mutter-$MAJOR/Meta-$MAJOR.gir"
		
