#BLOCK
		bin="$ROOT/usr/bin/simple-scan"
		test -x "$bin"
		readelf -d "$bin" | grep -q 'libsane'
		readelf -d "$bin" | grep -q 'libcolord'
		readelf -d "$bin" | grep -q 'libwebpmux'
		readelf -d "$bin" | grep -q 'libgusb'
		test -f "$ROOT/usr/share/man/man1/simple-scan.1"
		test -f "$ROOT/usr/share/applications/org.gnome.SimpleScan.desktop"
		test -f "$ROOT/usr/share/metainfo/org.gnome.SimpleScan.metainfo.xml"
		glib-compile-schemas --strict --dry-run "$ROOT/usr/share/glib-2.0/schemas"
		test -f "$ROOT/usr/share/help/C/simple-scan/index.page"
	
