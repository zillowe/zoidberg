export VER='51.1'
#BLOCK
			CARGO_NET_OFFLINE=true meson test -C build --print-errorlogs --no-rebuild
			test -x "$ROOT/usr/bin/papers"
			test -x "$ROOT/usr/bin/papers-thumbnailer"
			test -x "$ROOT/usr/bin/papers-previewer"
			backends=$(echo "$ROOT"/usr/lib/papers/*/backends)
			for b in pdf djvu tiff comics; do ls "$backends"/lib*$b*.so >/dev/null; done
			ls "$ROOT"/usr/lib/nautilus/extensions-4/*papers*.so >/dev/null
			test -f "$ROOT/usr/share/thumbnailers/papers.thumbnailer"
			test -f "$ROOT/usr/share/applications/org.gnome.Papers.desktop"
			test -f "$ROOT/usr/share/metainfo/org.gnome.Papers.metainfo.xml"
			test -f "$ROOT/usr/share/help/C/papers/index.page"
		
