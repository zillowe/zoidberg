#BLOCK
		meson test -C build --print-errorlogs
		test -x "$ROOT/usr/bin/sushi"
		ls "$ROOT"/usr/lib/sushi/libsushi*.so* >/dev/null
		ls "$ROOT"/usr/lib/sushi/girepository-1.0/Sushi-*.typelib >/dev/null
		ls "$ROOT"/usr/share/dbus-1/services/org.gnome.NautilusPreviewer.service >/dev/null
	
