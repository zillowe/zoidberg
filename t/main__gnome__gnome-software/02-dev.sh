export VER='51.1'
#BLOCK
			ls "$ROOT"/usr/include/gnome-software/gnome-software.h >/dev/null
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gnome-software)" = "$VER"
		
