export VER='1.6.1'
export SRC='libmypaint-1.6.1'
#BLOCK
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libmypaint)" = "$VER"
			test -f "$ROOT/usr/include/libmypaint-gegl/mypaint-gegl-surface.h"
			test -f "$ROOT/usr/lib/pkgconfig/libmypaint-gegl.pc"
			cat > mypaint-test.c <<'C'
#include <libmypaint/mypaint-brush.h>
#include <libmypaint/mypaint-fixed-tiled-surface.h>
int main(void)
{
	MyPaintBrush *brush = mypaint_brush_new();
	mypaint_brush_from_defaults(brush);
	MyPaintFixedTiledSurface *s = mypaint_fixed_tiled_surface_new(64, 64);
	MyPaintSurface *surface = (MyPaintSurface *)s;
	mypaint_surface_begin_atomic(surface);
	mypaint_brush_stroke_to(brush, surface, 10, 10, 1, 0, 0, 0.1, 1, 1, 0);
	mypaint_brush_stroke_to(brush, surface, 50, 50, 1, 0, 0, 0.1, 1, 1, 0);
	mypaint_surface_end_atomic(surface, NULL);
	mypaint_brush_unref(brush);
	mypaint_surface_unref(surface);
	return 0;
}
C
			gcc -I"$ROOT/usr/include/libmypaint" mypaint-test.c -o mypaint-test \
				-L"$ROOT/usr/lib" -lmypaint
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./mypaint-test
		
