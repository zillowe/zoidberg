export VER='49.2'
#BLOCK
			meson test -C build --print-errorlogs
			test -x "$ROOT/usr/bin/yelp"
			test -e "$ROOT/usr/lib/libyelp-1.so.0"
			ls "$ROOT"/usr/lib/yelp-1/web-process-extensions/*.so >/dev/null
			readelf -d "$ROOT/usr/lib/libyelp-1.so.0" | grep -q 'libwebkitgtk-6.0'
			ls "$ROOT"/usr/share/applications/*.desktop | grep -qi yelp
		
