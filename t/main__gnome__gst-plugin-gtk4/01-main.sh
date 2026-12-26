export VER='0.15.4'
#BLOCK
		export GST_PLUGIN_SYSTEM_PATH_1_0= GST_PLUGIN_PATH_1_0="$ROOT/usr/lib/gstreamer-1.0"
		export GST_REGISTRY_1_0="$PWD/gst-registry.bin"
		gst-inspect-1.0 gtk4paintablesink | grep -q 'GTK 4 Paintable Sink'
		gst-inspect-1.0 gtk4 | grep -q "$VER"
	
