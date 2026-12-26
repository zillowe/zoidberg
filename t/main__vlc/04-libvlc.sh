export SRC='vlc-3.0.24'
export VER='3.0.24'
#BLOCK
			LD_PRELOAD="$PWD/not-root.so" make -C "$SRC" check || { cat "$SRC/test-suite.log"; exit 1; }
			test -e "$ROOT/usr/lib/libvlc.so.5"
			test -e "$ROOT/usr/lib/libvlccore.so.9"
			test -x "$ROOT/usr/lib/vlc/vlc-cache-gen"
		
