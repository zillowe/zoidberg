export VER='0.15.4'
#BLOCK
		export GST_PLUGIN_PATH_1_0="$ROOT/usr/lib/gstreamer-1.0"
		export GST_REGISTRY_1_0="$PWD/gst-registry.bin"
		readelf -d "$ROOT/usr/lib/gstreamer-1.0/libgstdav1d.so" | grep -q 'NEEDED.*\[libdav1d\.so'
		gst-inspect-1.0 dav1ddec | grep -q 'Dav1d AV1 Decoder'
		gst-inspect-1.0 dav1d | grep -q "$VER"
		gst-launch-1.0 -q videotestsrc num-buffers=5 ! video/x-raw,width=64,height=64 \
			! av1enc cpu-used=8 ! av1parse ! dav1ddec ! fakesink
	
