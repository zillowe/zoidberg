export VER='51.1'
#BLOCK
			dbus-run-session -- meson test -C build --print-errorlogs
			test -x "$ROOT/usr/bin/gnome-software"
			for p in packagekit flatpak fwupd malcontent; do
				ls "$ROOT"/usr/lib/gnome-software/plugins-*/libgs_plugin_$p.so >/dev/null
			done
			ls "$ROOT"/usr/lib/gnome-software/libgnomesoftware.so* >/dev/null
			test -f "$ROOT/usr/share/applications/org.gnome.Software.desktop"
			ls "$ROOT"/usr/share/man/man1/gnome-software.1* >/dev/null
		
