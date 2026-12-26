export VER='3.58.1'
#BLOCK
			meson test -C build --print-errorlogs
			test -x "$ROOT/usr/lib/goa-daemon"
			ls "$ROOT"/usr/lib/libgoa-backend-1.0.so.* >/dev/null
			grep -q '^Exec=/usr/lib/goa-daemon' "$ROOT/usr/share/dbus-1/services/org.gnome.OnlineAccounts.service"
			ls "$ROOT"/usr/share/man/man*/goa-daemon.* >/dev/null
		
