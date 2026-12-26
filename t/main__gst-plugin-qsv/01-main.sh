#BLOCK
		so="$ROOT/usr/lib/gstreamer-1.0/libgstqsv.so"
		readelf -d "$so" | grep -qF '[libgstva-1.0.so.0]'
		readelf -d "$so" | grep -qF '[libgstcodecparsers-1.0.so.0]'
		if readelf -d "$so" | grep -q 'libvpl'; then exit 1; fi
		GST_REGISTRY_1_0="$PWD/registry-qsv.bin" gst-inspect-1.0 "$so" | grep -q 'qsv'
		rm -f registry-qsv.bin
	
