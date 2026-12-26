export VER='47.2'
#BLOCK
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gnome-bluetooth-3.0)" = "$VER"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gnome-bluetooth-ui-3.0)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/GnomeBluetooth-3.0.gir"
		
