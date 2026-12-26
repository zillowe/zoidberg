export VER='0.3.5'
#BLOCK
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion msgraph-1)" = "$VER"
			test -d "$ROOT/usr/include/msg"
		
