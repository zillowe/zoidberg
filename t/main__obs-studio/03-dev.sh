export VER='33.0.3'
#BLOCK
			test -f "$ROOT/usr/include/obs/obs-module.h"
			test -f "$ROOT/usr/lib/cmake/libobs/libobsConfig.cmake"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libobs
		
