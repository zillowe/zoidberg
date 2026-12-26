#BLOCK
		so="$ROOT/usr/lib/gstreamer-1.0/libgstmsdk.so"
		readelf -d "$so" | grep -qF '[libgstva-1.0.so.0]'
		readelf -d "$so" | grep -qF '[libvpl.so.2]'
		GST_REGISTRY_1_0="$PWD/registry-msdk.bin" gst-inspect-1.0 "$so" | grep -q 'msdk'
		rm -f registry-msdk.bin
	
