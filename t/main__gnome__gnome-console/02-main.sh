#BLOCK
		test -x "$ROOT/usr/bin/kgx"
		readelf -d "$ROOT/usr/bin/kgx" | grep -q 'libvte-2.91-gtk4'
		readelf -d "$ROOT/usr/bin/kgx" | grep -q 'libgtop-2.0'
		desktop-file-validate "$ROOT/usr/share/applications/org.gnome.Console.desktop"
		appstreamcli validate --no-net --explain "$ROOT/usr/share/metainfo/org.gnome.Console.metainfo.xml"
		glib-compile-schemas --strict --dry-run "$ROOT/usr/share/glib-2.0/schemas"
		test -f "$ROOT/usr/share/dbus-1/services/org.gnome.Console.service"
		test -f "$ROOT/usr/share/icons/hicolor/scalable/apps/org.gnome.Console.svg"
	
