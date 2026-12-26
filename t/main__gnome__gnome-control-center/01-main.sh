export VER='51.2.1'
#BLOCK
			export GSETTINGS_SCHEMA_DIR="$PWD/schemas"
			mkdir "$GSETTINGS_SCHEMA_DIR"
			glib-compile-schemas --targetdir="$GSETTINGS_SCHEMA_DIR" /usr/share/glib-2.0/schemas
			GTK_A11Y=none dbus-run-session xvfb-run -a -s '-nolisten local +iglx -noreset' \
				meson test -C build --print-errorlogs
			test -x "$ROOT/usr/bin/gnome-control-center"
			test "$(ls "$ROOT"/usr/share/applications/gnome-*-panel.desktop | wc -l)" -ge 15
			test -f "$ROOT/usr/share/applications/org.gnome.Settings.desktop"
			test -x "$ROOT/usr/lib/gnome-control-center-search-provider"
			ls "$ROOT"/usr/share/polkit-1/actions/org.gnome.controlcenter.*.policy >/dev/null
			readelf -d "$ROOT/usr/bin/gnome-control-center" | grep -q 'libmalcontent-0'
			readelf -d "$ROOT/usr/bin/gnome-control-center" | grep -q 'libnma-gtk4'
			ls "$ROOT"/usr/share/man/man1/gnome-control-center.1* >/dev/null
		
