#BLOCK
			grep -q 'EnvironmentFile=-/etc/conf.d/firewalld' "$ROOT/usr/lib/systemd/system/firewalld.service"
			grep -q '^FirewallBackend=nftables' "$ROOT/etc/firewalld/firewalld.conf"
			test -f "$ROOT/usr/lib/firewalld/zones/public.xml"
			test -f "$ROOT/usr/share/dbus-1/system.d/FirewallD.conf"
			test ! -e "$ROOT/usr/bin/firewall-config"
			ls "$ROOT"/usr/share/man/man1/firewall-cmd.1* >/dev/null
		
