export JSC='libjavascriptcoregtk-4.1'
export INCLUDE='usr/include/webkitgtk-4.1'
export VER='2.54.5'
export WEBKIT='libwebkit2gtk-4.1'
export LIBEXEC='usr/lib/webkit2gtk-4.1'
export API='4.1'
#BLOCK
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test "$("$ROOT/$LIBEXEC/jsc" -e 'print([1, 2, 3].map(x => x * 2).join(","))')" = 2,4,6
			for p in WebKitWebProcess WebKitNetworkProcess WebKitGPUProcess MiniBrowser; do
				test -x "$ROOT/$LIBEXEC/$p"
			done
			lib="$(echo "$ROOT"/usr/lib/"$WEBKIT".so.*.*)"
			test -e "$lib"
			test -e "$(echo "$ROOT"/usr/lib/"$JSC".so.*.*)"
			for l in libsoup-3.0 libgstwebrtc-1.0 librice-proto libhyphen libjxl libavif libfreetype libmanette-0.2 libenchant-2 libseccomp; do
				readelf -d "$lib" | grep -q "NEEDED.*$l" || { echo "not linked: $l" >&2; exit 1; }
			done
			ls "$ROOT"/usr/lib/girepository-1.0/JavaScriptCore-"$API".typelib >/dev/null
			ls "$ROOT"/usr/share/locale/*/LC_MESSAGES/WebKitGTK-"$API".mo >/dev/null
			! ls "$ROOT"/usr/lib/pkgconfig 2>/dev/null
		
