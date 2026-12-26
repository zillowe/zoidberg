export SRC='ibus-m17n-1.4.42'
#BLOCK
		make -C "$SRC" check
		readelf -d "$ROOT/usr/lib/ibus/ibus-engine-m17n" | grep -q 'libm17n'
		readelf -d "$ROOT/usr/lib/ibus/ibus-setup-m17n" | grep -q 'libgtk-4\.so'
		grep -q '/usr/lib/ibus/ibus-engine-m17n' "$ROOT/usr/share/ibus/component/m17n.xml"
		test -s "$ROOT/usr/share/ibus-m17n/default.xml"
		test -f "$ROOT/usr/share/glib-2.0/schemas/org.freedesktop.ibus.engine.m17n.gschema.xml"
	
