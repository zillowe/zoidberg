#BLOCK
		meson test -C build --print-errorlogs
		test -x "$ROOT/usr/lib/gnome-initial-setup"
		test -x "$ROOT/usr/lib/gnome-initial-setup-copy-worker"
		test -f "$ROOT/usr/share/gnome-session/sessions/gnome-initial-setup.session"
		test -f "$ROOT/usr/share/gnome-shell/modes/initial-setup.json"
		test -f "$ROOT/usr/lib/sysusers.d/gnome-initial-setup.conf"
		ls "$ROOT"/usr/share/polkit-1/rules.d/20-gnome-initial-setup.rules >/dev/null
		readelf -d "$ROOT/usr/lib/gnome-initial-setup" | grep -q 'libmalcontent-ui-1'
		if readelf -d "$ROOT/usr/lib/gnome-initial-setup" | grep -q 'libwebkitgtk'; then
			exit 1
		fi
	
