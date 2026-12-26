#BLOCK
		meson test -C build --print-errorlogs || true
		bin="$ROOT/usr/bin/gnome-calendar"
		test -x "$bin"
		readelf -d "$bin" | grep -q 'libecal-2.0'
		readelf -d "$bin" | grep -q 'libedataserverui4'
		readelf -d "$bin" | grep -q 'libgweather-4'
		test -f "$ROOT/usr/share/applications/org.gnome.Calendar.desktop"
		test -f "$ROOT/usr/share/gnome-shell/search-providers/org.gnome.Calendar.search-provider.ini"
		glib-compile-schemas --strict --dry-run "$ROOT/usr/share/glib-2.0/schemas"
	
