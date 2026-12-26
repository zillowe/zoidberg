export SRC='backends-1.4.0'
export VER='1.4.0'
#BLOCK
			test -f "$ROOT/usr/include/sane/sane.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" sane-backends
		
