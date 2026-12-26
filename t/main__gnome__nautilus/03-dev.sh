export VER='51.2'
#BLOCK
			test -f "$ROOT/usr/include/nautilus/libnautilus-extension/nautilus-menu-provider.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libnautilus-extension-4)" = "$VER"
		
