#BLOCK
			test -x "$ROOT/usr/bin/firewall-config"
			test -f "$ROOT/usr/share/firewalld/firewall-config.glade"
			grep -q 'Gtk' "$ROOT/usr/bin/firewall-config"
			test ! -e "$ROOT/usr/bin/firewall-applet"
			test -f "$ROOT/usr/share/applications/firewall-config.desktop"
		
