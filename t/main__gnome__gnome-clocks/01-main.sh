#BLOCK
		bin="$ROOT/usr/bin/gnome-clocks"
		test -x "$bin"
		readelf -d "$bin" | grep -q 'libgweather-4'
		readelf -d "$bin" | grep -q 'libgnome-desktop-4'
		test -f "$ROOT/usr/share/applications/org.gnome.clocks.desktop"
		test -f "$ROOT/usr/share/metainfo/org.gnome.clocks.metainfo.xml"
		test -f "$ROOT/usr/share/gnome-shell/search-providers/org.gnome.clocks.search-provider.ini"
		test -f "$ROOT/usr/share/help/C/gnome-clocks/index.page"
	
