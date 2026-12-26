export VER='3.40.0'
#BLOCK
			dbus-run-session xvfb-run -a -s '-nolisten local' \
				meson test -C build --print-errorlogs
			test -x "$ROOT/usr/bin/glade"
			test -x "$ROOT/usr/bin/glade-previewer"
			readelf -d "$(ls "$ROOT"/usr/lib/libgladeui-2.so.?? | head -n1)" | grep -q 'libgtk-3'
			test -s "$ROOT/usr/lib/girepository-1.0/Gladeui-2.0.typelib"
			for c in gtk+ webkit2gtk; do
				test -f "$ROOT/usr/share/glade/catalogs/$c.xml"
			done
			for m in gladegtk gladegjs gladepython gladewebkit2gtk; do
				ls "$ROOT"/usr/lib/glade/modules/lib$m.so >/dev/null
			done
			ls "$ROOT"/usr/share/man/man1/glade.1* >/dev/null
		
