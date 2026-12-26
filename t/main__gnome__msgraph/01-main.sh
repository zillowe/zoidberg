export VER='0.3.5'
#BLOCK
			meson test -C build --print-errorlogs
			ls "$ROOT"/usr/lib/libmsgraph-1.so.* >/dev/null
			readelf -d "$ROOT"/usr/lib/libmsgraph-1.so.? | grep -q 'libgoa-1.0'
			test -s "$ROOT/usr/lib/girepository-1.0/Msg-1.typelib"
		
