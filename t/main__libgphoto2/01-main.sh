export VER='2.5.33'
export SRC='libgphoto2-2.5.33'
#BLOCK
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libgphoto2.so.6"
			test -e "$ROOT/usr/lib/libgphoto2_port.so.12"
			ls "$ROOT"/usr/lib/libgphoto2/*/ptp2.so >/dev/null
			ls "$ROOT"/usr/lib/libgphoto2_port/*/usb1.so >/dev/null
			grep -q 'ID_GPHOTO2' "$ROOT/usr/lib/udev/hwdb.d/20-gphoto.hwdb"
			grep -q 'ID_GPHOTO2' "$ROOT/usr/lib/udev/rules.d/40-gphoto.rules"
		
