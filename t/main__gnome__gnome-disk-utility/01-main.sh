#BLOCK
		bin="$ROOT/usr/bin/gnome-disks"
		test -x "$bin"
		readelf -d "$bin" | grep -q 'libudisks2'
		readelf -d "$bin" | grep -q 'libhandy-1'
		readelf -d "$bin" | grep -q 'libdvdread'
		test -x "$ROOT/usr/bin/gnome-disk-image-mounter"
		test -x "$ROOT/usr/lib/gsd-disk-utility-notify"
		test -f "$ROOT/etc/xdg/autostart/org.gnome.SettingsDaemon.DiskUtilityNotify.desktop"
		test -f "$ROOT/usr/share/man/man1/gnome-disks.1"
		test -f "$ROOT/usr/share/man/man1/gnome-disk-image-mounter.1"
		test -f "$ROOT/usr/share/applications/org.gnome.DiskUtility.desktop"
		test -f "$ROOT/usr/share/metainfo/org.gnome.DiskUtility.appdata.xml"
	
