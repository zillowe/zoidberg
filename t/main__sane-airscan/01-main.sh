export SRC='sane-airscan-0.99.38'
#BLOCK
		make -C "$SRC" check
		test -e "$ROOT/usr/lib/sane/libsane-airscan.so.1"
		grep -q "^airscan" "$ROOT/etc/sane.d/dll.d/airscan"
		test -f "$ROOT/etc/sane.d/airscan.conf"
		test -x "$ROOT/usr/bin/airscan-discover"
	
