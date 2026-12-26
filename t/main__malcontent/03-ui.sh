export VER='0.14.0'
#BLOCK
			test -x "$ROOT/usr/bin/malcontent-control"
			test -e "$ROOT/usr/lib/libmalcontent-ui-1.so.1"
			test -s "$ROOT/usr/lib/girepository-1.0/MalcontentUi-1.typelib"
			readelf -d "$ROOT/usr/lib/libmalcontent-ui-1.so.1" | grep -q 'libadwaita-1'
			test -f "$ROOT/usr/share/applications/org.freedesktop.MalcontentControl.desktop"
			test -f "$ROOT/usr/share/polkit-1/actions/org.freedesktop.MalcontentControl.policy"
		
