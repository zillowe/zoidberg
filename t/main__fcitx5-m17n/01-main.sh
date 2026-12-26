#BLOCK
		set -- "$ROOT"/usr/lib/fcitx5/*m17n.so
		readelf -d "$1" | grep -q 'libm17n'
		grep -q '^Library=' "$ROOT/usr/share/fcitx5/addon/m17n.conf"
		test -s "$ROOT/usr/share/fcitx5/m17n/default"
		test -s "$ROOT/usr/share/metainfo/org.fcitx.Fcitx5.Addon.M17N.metainfo.xml"
	
