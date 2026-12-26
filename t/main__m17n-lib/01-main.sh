export SRC='m17n-lib-1.8.7'
export VER='1.8.7'
#BLOCK
			test -e "$ROOT/usr/lib/libm17n.so.0"
			test -e "$ROOT/usr/lib/m17n/1.0/libm17n-X.so"
			test -e "$ROOT/usr/lib/m17n/1.0/libm17n-gd.so"
			readelf -d "$ROOT/usr/lib/m17n/1.0/libmimx-anthy.so" | grep -q 'libanthy-unicode'
			readelf -d "$ROOT/usr/lib/libm17n-gui.so.0" | grep -q 'libotf'
			cat > m17n-test.c <<'EOF'
#include <m17n.h>
int main(void) {
	M17N_INIT();
	if (merror_code != MERROR_NONE) return 1;
	MInputMethod *im = minput_open_im(msymbol("vi"), msymbol("telex"), NULL);
	if (!im) return 2;
	minput_close_im(im);
	M17N_FINI();
	return 0;
}
EOF
			cc -o m17n-test m17n-test.c -I"$SRC/src" -L"$SRC/src/.libs" -lm17n -lm17n-core
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./m17n-test
		
