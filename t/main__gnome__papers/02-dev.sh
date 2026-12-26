export VER='51.1'
#BLOCK
			test -d "$ROOT/usr/include/papers"
			pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --exists papers-view-4.0
		
