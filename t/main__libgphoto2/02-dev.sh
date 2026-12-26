export VER='2.5.33'
export SRC='libgphoto2-2.5.33'
#BLOCK
pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libgphoto2 libgphoto2_port
