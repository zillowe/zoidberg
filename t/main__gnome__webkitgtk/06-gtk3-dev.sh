export JSC='libjavascriptcoregtk-4.1'
export INCLUDE='usr/include/webkitgtk-4.1'
export VER='2.54.5'
export WEBKIT='libwebkit2gtk-4.1'
export LIBEXEC='usr/lib/webkit2gtk-4.1'
export API='4.1'
#BLOCK
			test -d "$ROOT/$INCLUDE"
			for pc in "$ROOT"/usr/lib/pkgconfig/*.pc; do
				test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion "$(basename "$pc" .pc)")" = "$VER"
			done
			ls "$ROOT"/usr/share/gir-1.0/JavaScriptCore-"$API".gir >/dev/null
			test -L "$ROOT/usr/lib/$WEBKIT.so"
		
