export SRC='backends-1.4.0'
export VER='1.4.0'
#BLOCK
			make -C "$SRC" check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/scanimage" --version | grep -F "$VER"
			ls "$ROOT"/usr/lib/sane/libsane-escl.so.1 >/dev/null
			readelf -d "$ROOT/usr/lib/sane/libsane-escl.so.1" | grep -q 'libpoppler-glib'
			grep -q 'libsane_matched' "$ROOT/usr/lib/udev/rules.d/65-sane.rules"
			test -s "$ROOT/usr/lib/udev/hwdb.d/20-sane.hwdb"
			test -f "$ROOT/usr/lib/sysusers.d/sane.conf"
			test -f "$ROOT/etc/sane.d/dll.conf"
		
