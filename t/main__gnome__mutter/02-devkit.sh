export MAJOR='51'
export VER='51.2'
#BLOCK
			test -x "$ROOT/usr/lib/mutter-devkit"
			readelf -d "$ROOT/usr/lib/mutter-devkit" | grep -q 'libei.so'
		
