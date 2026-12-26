#BLOCK
		dbus-run-session -- meson test -C build --print-errorlogs
		d="$ROOT/usr/lib/grilo-0.3"
		for p in bookmarks chromaprint daap dleyna dpap filesystem flickr freebox gravatar localmetadata \
		    luafactory magnatune metadatastore opticalmedia podcasts shoutcast thetvdb tmdb tracker3; do
		    test -e "$d/libgrl$p.so"
		done
		readelf -d "$d/libgrlluafactory.so" | grep -q 'liblua5.4'
		readelf -d "$d/libgrldaap.so" | grep -q 'libdmapsharing-4.0'
		ls "$ROOT"/usr/share/grilo-plugins/grl-lua-factory/*.lua >/dev/null
	
