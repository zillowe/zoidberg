#BLOCK
		bin="$ROOT/usr/bin/epiphany"
		test -x "$bin"
		readelf -d "$ROOT/usr/lib/epiphany/libephymain.so" | grep -q 'libwebkitgtk-6.0'
		ls "$ROOT"/usr/lib/epiphany/web-process-extensions/libephywebprocessextension.so >/dev/null
		test -x "$ROOT/usr/lib/epiphany-search-provider"
		test -x "$ROOT/usr/lib/epiphany-webapp-provider"
		test -f "$ROOT/usr/share/man/man1/epiphany.1"
		desktop-file-validate "$ROOT/usr/share/applications/org.gnome.Epiphany.desktop"
		appstreamcli validate --no-net --explain "$ROOT/usr/share/metainfo/org.gnome.Epiphany.metainfo.xml"
		glib-compile-schemas --strict --dry-run "$ROOT/usr/share/glib-2.0/schemas"
		test -f "$ROOT/usr/share/help/C/epiphany/index.page"
	
