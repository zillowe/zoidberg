#BLOCK
		CARGO_NET_OFFLINE=true meson test -C build --no-rebuild --print-errorlogs
		bin="$ROOT/usr/bin/loupe"
		test -x "$bin"
		readelf -d "$bin" | grep -q 'libadwaita-1'
		test -f "$ROOT/usr/share/applications/org.gnome.Loupe.desktop"
		test -f "$ROOT/usr/share/metainfo/org.gnome.Loupe.metainfo.xml"
		glib-compile-schemas --strict --dry-run "$ROOT/usr/share/glib-2.0/schemas"
		test -f "$ROOT/usr/share/help/C/loupe/index.page"
	
