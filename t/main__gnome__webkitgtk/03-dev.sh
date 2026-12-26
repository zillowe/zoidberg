export JSC='libjavascriptcoregtk-6.0'
export INCLUDE='usr/include/webkitgtk-6.0'
export VER='2.54.5'
export WEBKIT='libwebkitgtk-6.0'
export LIBEXEC='usr/lib/webkitgtk-6.0'
export API='6.0'
#BLOCK
			test -d "$ROOT/$INCLUDE"
			for pc in "$ROOT"/usr/lib/pkgconfig/*.pc; do
				test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion "$(basename "$pc" .pc)")" = "$VER"
			done
			ls "$ROOT"/usr/share/gir-1.0/JavaScriptCore-"$API".gir >/dev/null
			test -L "$ROOT/usr/lib/$WEBKIT.so"
		
