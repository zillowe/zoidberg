export VER='4.1.1'
export SRC='gmic-4.1.1'
#BLOCK
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			t="$(mktemp -d)"
			"$ROOT/usr/bin/gmic" 64,64,1,3,'x*y' blur 2 normalize 0,255 output "$t/probe.png"
			test -s "$t/probe.png"
			"$ROOT/usr/bin/gmic" input "$t/probe.png" echo '{w},{h},{s}' 2>&1 | grep -q '64,64,3'
			readelf -d "$ROOT/usr/bin/gmic" | grep -q 'libgmic\.so\.1'
			readelf -d "$ROOT/usr/lib/libgmic.so.1" | grep -q 'libfftw3'
			test -f "$ROOT/usr/share/gmic/gmic_cluts.gmz"
			test -f "$ROOT/usr/share/man/man1/gmic.1"
			rm -r "$t"
		
