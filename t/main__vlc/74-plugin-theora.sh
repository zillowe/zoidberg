#BLOCK
			test -n "$(find "$ROOT" -mindepth 1 -type f | head -n1)"
			find "$ROOT" -name '*_plugin.so' | while read -r f; do
				nm -D "$f" | grep -q 'vlc_entry__3_0_0' || { echo "not a VLC 3 module: $f" >&2; exit 1; }
			done
		
