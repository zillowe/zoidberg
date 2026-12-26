#BLOCK
		test -e "$ROOT/usr/bin/gnome-characters"
		test -f "$ROOT/usr/share/org.gnome.Characters/org.gnome.Characters"
		lib=$(ls "$ROOT"/usr/lib/org.gnome.Characters/libgc.so* | head -1)
		readelf -d "$lib" | grep -q 'libpangoft2'
		test -s "$ROOT/usr/lib/org.gnome.Characters/girepository-1.0/Gc-1.0.typelib"
		test -f "$ROOT/usr/share/applications/org.gnome.Characters.desktop"
		test -f "$ROOT/usr/share/gnome-shell/search-providers/org.gnome.Characters.search-provider.ini"
	
