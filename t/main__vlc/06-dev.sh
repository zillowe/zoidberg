export SRC='vlc-3.0.24'
export VER='3.0.24'
#BLOCK
			test -f "$ROOT/usr/include/vlc/vlc.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libvlc)" = "$VER"
			pkg-config --exists --with-path="$ROOT/usr/lib/pkgconfig" vlc-plugin
		
