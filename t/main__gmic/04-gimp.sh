export VER='4.1.1'
export SRC='gmic-4.1.1'
#BLOCK
			f="$(find "$ROOT/usr/lib/gimp" -type f -name gmic_gimp_qt)"
			test -x "$f"
			readelf -d "$f" | grep -q 'libgimp-3'
		
