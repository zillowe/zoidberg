export VER='51.1'
#BLOCK
			test -f "$ROOT/usr/include/gcalc-2/gcalc/gcalc.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gcalc-2)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/GCalc-2.gir"
			test -f "$ROOT/usr/share/vala/vapi/gcalc-2.vapi"
			test -f "$ROOT/usr/share/vala/vapi/gci-1.vapi"
		
