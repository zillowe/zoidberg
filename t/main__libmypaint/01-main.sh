export VER='1.6.1'
export SRC='libmypaint-1.6.1'
#BLOCK
			make -C "$SRC" -j"$(nproc)" check
			test -e "$ROOT/usr/lib/libmypaint.so.0"
			readelf -d "$ROOT/usr/lib/libmypaint.so.0" | grep -q 'libjson-c'
			test -f "$ROOT/usr/lib/girepository-1.0/MyPaint-1.6.typelib"
			test ! -e "$ROOT/usr/lib/libmypaint-gegl.so.0"
		
