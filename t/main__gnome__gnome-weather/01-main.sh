#BLOCK
		test -e "$ROOT/usr/bin/gnome-weather"
		test -f "$ROOT/usr/share/org.gnome.Weather/org.gnome.Weather"
		ls "$ROOT"/usr/share/org.gnome.Weather/*.gresource >/dev/null
		test -f "$ROOT/usr/share/applications/org.gnome.Weather.desktop"
		test -f "$ROOT/usr/share/gnome-shell/search-providers/org.gnome.Weather.search-provider.ini"
	
