export VER='0.15.12'
#BLOCK
			meson test -C build --print-errorlogs -t 4 || echo "folks: some upstream tests failed (not fatal, as in Arch Linux)"
			for l in folks folks-dummy folks-eds; do
				ls "$ROOT"/usr/lib/lib$l.so.* >/dev/null
			done
			for b in bluez dummy eds ofono key-file; do
				ls "$ROOT"/usr/lib/folks/*/backends/$b/*.so >/dev/null
			done
			if ls "$ROOT"/usr/lib/folks/*/backends/telepathy >/dev/null 2>&1; then
				exit 1
			fi
			test -x "$ROOT/usr/bin/folks-inspect"
			test -s "$ROOT/usr/lib/girepository-1.0/Folks-0.7.typelib"
		
