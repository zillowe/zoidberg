export VER='51.1'
#BLOCK
			meson test -C build --print-errorlogs
			bin="$ROOT/usr/bin/gnome-calculator"
			test -x "$bin"
			readelf -d "$bin" | grep -q 'libgtksourceview-5'
			readelf -d "$bin" | grep -q 'libmpfr'
			test "$(echo '2^10+sqrt(16)' | LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/gcalccmd" | tr -d '> ')" = "1028"
			test -x "$ROOT/usr/lib/gnome-calculator-search-provider"
			test -f "$ROOT/usr/share/gnome-shell/search-providers/org.gnome.Calculator-search-provider.ini"
			ls "$ROOT"/usr/lib/libgcalc-2.so.* "$ROOT"/usr/lib/libgci-1.so.* >/dev/null
			test -s "$ROOT/usr/lib/girepository-1.0/GCalc-2.typelib"
			test -s "$ROOT/usr/lib/girepository-1.0/GCi-1.typelib"
			test -f "$ROOT/usr/share/applications/org.gnome.Calculator.desktop"
			test -f "$ROOT/usr/share/help/C/gnome-calculator/index.page"
		
