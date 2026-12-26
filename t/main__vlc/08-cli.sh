export SRC='vlc-3.0.24'
export VER='3.0.24'
#BLOCK
			LD_PRELOAD="$PWD/not-root.so" "$SRC/vlc" --version 2>/dev/null | grep -q "^VLC version $VER"
			test -x "$ROOT/usr/bin/cvlc"
		
