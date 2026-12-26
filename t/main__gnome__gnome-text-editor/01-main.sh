#BLOCK
		test -x "$ROOT/usr/bin/gnome-text-editor"
		readelf -d "$ROOT/usr/bin/gnome-text-editor" | grep -q 'libeditorconfig'
		readelf -d "$ROOT/usr/bin/gnome-text-editor" | grep -q 'libspelling-1'
		readelf -d "$ROOT/usr/bin/gnome-text-editor" | grep -q 'libgtksourceview-5'
		test -f "$ROOT/usr/share/applications/org.gnome.TextEditor.desktop"
		test -f "$ROOT/usr/share/metainfo/org.gnome.TextEditor.metainfo.xml"
		glib-compile-schemas --strict --dry-run "$ROOT/usr/share/glib-2.0/schemas"
		test -f "$ROOT/usr/share/help/C/gnome-text-editor/index.page"
	
