export VER='33.0.3'
#BLOCK
			lib="$ROOT/usr/lib/obs-modules/core"
			test -x "$lib/obs-browser-page"
			readelf -d "$lib/obs-browser.so" | grep -q 'NEEDED.*\[libcef.so\]'
			readelf -d "$lib/obs-browser.so" | grep -E 'R(UN)?PATH' | grep -q '/usr/lib/cef'
			readelf -d "$lib/obs-browser-page" | grep -q 'NEEDED.*\[libcef.so\]'
		
