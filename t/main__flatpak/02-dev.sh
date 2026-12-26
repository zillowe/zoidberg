export VER='1.18.6'
#BLOCK
			test -f "$ROOT/usr/include/flatpak/flatpak.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion flatpak)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Flatpak-1.0.gir"
		
