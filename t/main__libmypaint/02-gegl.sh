export VER='1.6.1'
export SRC='libmypaint-1.6.1'
#BLOCK
			readelf -d "$ROOT/usr/lib/libmypaint-gegl.so.0" | grep -q 'libgegl-0.4'
			test -f "$ROOT/usr/lib/girepository-1.0/MyPaintGegl-1.6.typelib"
		
