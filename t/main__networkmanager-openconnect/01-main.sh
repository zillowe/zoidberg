export SRC='NetworkManager-openconnect-1.2.10'
export VER='1.2.10'
#BLOCK
			test -f "$ROOT/usr/lib/NetworkManager/VPN/nm-openconnect-service.name"
			grep -q "^service=org.freedesktop.NetworkManager.openconnect" "$ROOT/usr/lib/NetworkManager/VPN/nm-openconnect-service.name"
			test -x "$ROOT/usr/lib/nm-openconnect-service"
			test -f "$ROOT/usr/share/dbus-1/system.d/nm-openconnect-service.conf"
			test ! -e "$ROOT/usr/lib/nm-openconnect-auth-dialog"
			readelf -d "$ROOT/usr/lib/nm-openconnect-service-openconnect-helper" >/dev/null
		
