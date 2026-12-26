export SRC='gst-editing-services-1.28.10'
export VER='1.28.10'
#BLOCK
			test -e "$ROOT/usr/lib/libges-1.0.so.0"
			test -f "$ROOT/usr/lib/girepository-1.0/GES-1.0.typelib"
			ls "$ROOT"/usr/lib/python3*/site-packages/gi/overrides/GES.py >/dev/null
			export GST_PLUGIN_PATH_1_0="$PWD/build/plugins"
			export GST_REGISTRY_1_0="$PWD/registry.bin"
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			gst-inspect-1.0 nlecomposition | grep -q 'nlecomposition'
			"$ROOT/usr/bin/ges-launch-1.0" --videosink=fakesink --audiosink=fakesink +test-clip blue duration=1.0
			rm -f registry.bin
		
