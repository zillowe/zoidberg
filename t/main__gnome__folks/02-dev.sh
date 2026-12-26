export VER='0.15.12'
#BLOCK
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion folks)" = "$VER"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion folks-eds)" = "$VER"
			ls "$ROOT"/usr/share/vala/vapi/folks.vapi >/dev/null
		
