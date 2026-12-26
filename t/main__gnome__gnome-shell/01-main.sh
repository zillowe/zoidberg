export VER='51.2'
export MAJOR='51'
#BLOCK
			test -x "$ROOT/usr/bin/gnome-shell"
			test -x "$ROOT/usr/bin/gnome-extensions"
			for l in shell st; do
				test -e "$ROOT/usr/lib/gnome-shell/lib$l-$MAJOR.so"
			done
			for t in Shell St Gvc; do
				ls "$ROOT"/usr/lib/gnome-shell/$t-*.typelib >/dev/null
			done
			for h in gnome-shell-calendar-server gnome-shell-perf-helper \
				gnome-shell-portal-helper; do
				test -x "$ROOT/usr/lib/$h"
			done
			readelf -d "$ROOT/usr/bin/gnome-shell" | grep -q "libmutter-$MAJOR.so"
			test -f "$ROOT/usr/lib/systemd/user/org.gnome.Shell@.service"
			test -f "$ROOT/usr/share/glib-2.0/schemas/org.gnome.shell.gschema.xml"
			ls "$ROOT"/usr/share/man/man1/gnome-extensions.1* >/dev/null
			ls "$ROOT"/usr/share/gnome-control-center/keybindings/*.xml >/dev/null
		
