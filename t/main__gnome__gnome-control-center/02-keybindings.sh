export VER='51.2.1'
#BLOCK
			test -f "$ROOT/usr/share/pkgconfig/gnome-keybindings.pc"
			ls "$ROOT"/usr/share/gnome-control-center/keybindings/*.xml >/dev/null
			ls "$ROOT"/usr/share/gettext/its/gnome-keybindings.its >/dev/null
		
