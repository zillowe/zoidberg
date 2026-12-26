#BLOCK
		bin="$ROOT/usr/bin/gnome-contacts"
		test -x "$bin"
		readelf -d "$bin" | grep -q 'libfolks'
		readelf -d "$bin" | grep -q 'libqrencode'
		readelf -d "$bin" | grep -q 'libgoa-1.0'
		test -x "$ROOT/usr/lib/gnome-contacts-search-provider"
		test -f "$ROOT/usr/share/man/man1/gnome-contacts.1"
		test -f "$ROOT/usr/share/applications/org.gnome.Contacts.desktop"
		test -f "$ROOT/usr/share/metainfo/org.gnome.Contacts.metainfo.xml"
		test -f "$ROOT/usr/share/gnome-shell/search-providers/org.gnome.Contacts.search-provider.ini"
	
