export VER='51.2'
#BLOCK
			(
				export XDG_RUNTIME_DIR="$PWD/runtime-dir"
				mkdir -p -m 700 "$XDG_RUNTIME_DIR"
				export WAYLAND_DISPLAY="wl-zoi-$$"
				weston --backend=headless --socket="$WAYLAND_DISPLAY" --idle-time=0 &
				weston_pid=$!
				trap 'kill "$weston_pid"; wait' EXIT
				for i in $(seq 50); do test -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" && break; sleep 0.2; done
				export NO_AT_BRIDGE=1 GTK_A11Y=none
				meson test -C build --print-errorlogs --no-suite tracker
			)
			test -x "$ROOT/usr/bin/nautilus"
			readelf -d "$ROOT/usr/bin/nautilus" | grep -q 'libtinysparql-3.0'
			readelf -d "$ROOT/usr/bin/nautilus" | grep -q 'libgnome-autoar-0'
			test -f "$ROOT/usr/share/applications/org.gnome.Nautilus.desktop"
			test -f "$ROOT/usr/share/glib-2.0/schemas/org.gnome.nautilus.gschema.xml"
			ls "$ROOT"/usr/share/dbus-1/services/org.gnome.Nautilus*.service >/dev/null
		
