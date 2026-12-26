#BLOCK
		meson test -C build --print-errorlogs
		test -x "$ROOT/usr/lib/xdg-desktop-portal-gnome"
		test -f "$ROOT/usr/share/xdg-desktop-portal/portals/gnome.portal"
		test -f "$ROOT/usr/share/dbus-1/services/org.freedesktop.impl.portal.desktop.gnome.service"
		test -f "$ROOT/usr/lib/systemd/user/xdg-desktop-portal-gnome.service"
		grep -q 'org.freedesktop.impl.portal.FileChooser' "$ROOT/usr/share/xdg-desktop-portal/portals/gnome.portal"
	
