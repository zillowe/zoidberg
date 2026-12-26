export SRC='gst-editing-services-1.28.10'
export VER='1.28.10'
#BLOCK
			test -f "$ROOT/usr/include/gstreamer-1.0/ges/ges.h"
			test -f "$ROOT/usr/share/gir-1.0/GES-1.0.gir"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gst-editing-services-1.0)" = "$VER"
		
