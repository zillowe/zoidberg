export SRC='NetworkManager-openconnect-1.2.10'
export VER='1.2.10'
#BLOCK
			readelf -d "$ROOT/usr/lib/NetworkManager/libnm-vpn-plugin-openconnect-editor.so" | grep -q 'libgtk-3'
			readelf -d "$ROOT/usr/lib/NetworkManager/libnm-gtk4-vpn-plugin-openconnect-editor.so" | grep -q 'libgtk-4'
			test -x "$ROOT/usr/lib/nm-openconnect-auth-dialog"
			test ! -e "$ROOT/usr/lib/NetworkManager/VPN"
			readelf -d "$ROOT/usr/lib/nm-openconnect-auth-dialog" | grep -q 'libwebkit2gtk-4\.1'
		
