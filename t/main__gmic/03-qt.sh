export VER='4.1.1'
export SRC='gmic-4.1.1'
#BLOCK
			test -x "$ROOT/usr/bin/gmic_qt"
			readelf -d "$ROOT/usr/bin/gmic_qt" | grep -q 'libQt6Widgets'
			test -f "$ROOT/usr/share/applications/gmic_qt.desktop"
		
