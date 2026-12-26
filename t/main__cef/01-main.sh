export VER='151.3.24'
export CHROMIUM_VER='151.0.7922.174'
export SHORT='2384915'
#BLOCK
			lib="$ROOT/usr/lib/cef"
			grep -q "CEF_VERSION \"$VER+g$SHORT+chromium-$CHROMIUM_VER\"" distrib_minimal/include/cef_version.h
			needed=$(readelf -d "$lib/libcef.so" | sed -n 's/.*Shared library: \[\(.*\)\]/\1/p')
			for so in libnss3 libdrm libfontconfig libfreetype libharfbuzz libjpeg libwebp libxml2 libopus libdav1d libzstd libminizip libbrotlidec libopenh264 libpulse; do
				printf '%s\n' "$needed" | grep -q "^$so\.so" || { echo "missing $so"; exit 1; }
			done
			test -u "$lib/chrome-sandbox"
			test -f "$lib/icudtl.dat"
			test -f "$lib/resources.pak"
			test -f "$lib/v8_context_snapshot.bin"
			test -d "$lib/locales"
		
