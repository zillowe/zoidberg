#BLOCK
		CARGO_NET_OFFLINE=true meson test -C build --no-rebuild --print-errorlogs || true
		bin="$ROOT/usr/bin/snapshot"
		test -x "$bin"
		readelf -d "$bin" | grep -q 'libgstreamer-1.0'
		readelf -d "$bin" | grep -q 'libadwaita-1'
		test -f "$ROOT/usr/share/applications/org.gnome.Snapshot.desktop"
		test -f "$ROOT/usr/share/metainfo/org.gnome.Snapshot.metainfo.xml"
		glib-compile-schemas --strict --dry-run "$ROOT/usr/share/glib-2.0/schemas"
	
