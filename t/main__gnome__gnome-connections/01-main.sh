#BLOCK
		bin="$ROOT/usr/bin/gnome-connections"
		test -x "$bin"
		readelf -d "$bin" | grep -q 'libgtk-vnc-2.0'
		readelf -d "$bin" | grep -q 'libspice-client-gtk-3.0'
		lib=$(ls "$ROOT"/usr/lib/gnome-connections/libgtk-frdp-*.so* | head -1)
		readelf -d "$lib" | grep -q 'libfreerdp3'
		test -f "$ROOT/usr/share/applications/org.gnome.Connections.desktop"
		test -f "$ROOT/usr/share/metainfo/org.gnome.Connections.metainfo.xml"
		test -f "$ROOT/usr/share/help/C/gnome-connections/index.page"
	
