export VER='47.2'
#BLOCK
			meson test -C build --print-errorlogs
			test -x "$ROOT/usr/bin/bluetooth-sendto"
			ls "$ROOT"/usr/lib/libgnome-bluetooth-3.0.so.* >/dev/null
			ls "$ROOT"/usr/lib/libgnome-bluetooth-ui-3.0.so.* >/dev/null
			test -s "$ROOT/usr/lib/girepository-1.0/GnomeBluetooth-3.0.typelib"
		
