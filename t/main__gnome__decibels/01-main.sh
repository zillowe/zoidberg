#BLOCK
		test -x "$ROOT/usr/bin/org.gnome.Decibels"
		test "$(readlink "$ROOT/usr/bin/decibels")" = org.gnome.Decibels
		ls "$ROOT"/usr/share/org.gnome.Decibels/*.gresource >/dev/null
		test -f "$ROOT/usr/share/applications/org.gnome.Decibels.desktop"
		test -f "$ROOT/usr/share/metainfo/org.gnome.Decibels.metainfo.xml"
	
