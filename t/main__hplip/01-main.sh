#BLOCK
		test -x "$ROOT/usr/lib/cups/filter/hpcups"
		test -x "$ROOT/usr/lib/cups/backend/hp"
		ls "$ROOT"/usr/lib/sane/libsane-hpaio.so.1 >/dev/null
		readelf -d "$ROOT/usr/lib/sane/libsane-hpaio.so.1" | grep -q 'libhpip'
		grep -qx 'hpaio' "$ROOT/etc/sane.d/dll.d/hpaio"
		ls "$ROOT"/usr/share/cups/drv/hp/hpcups.drv >/dev/null
		test -f "$ROOT/usr/share/hplip/data/models/models.dat"
		test -f "$ROOT/etc/hp/hplip.conf"
		test ! -e "$ROOT/usr/share/hplip/ui5"
		test ! -e "$ROOT/usr/bin/hp-toolbox"
		# hp-setup's hpijs lookup goes through @main/foomatic-db-engine.
		grep -rqi 'foomatic' "$ROOT/usr/share/hplip"
	
