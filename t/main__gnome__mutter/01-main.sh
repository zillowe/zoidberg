export MAJOR='51'
export VER='51.2'
#BLOCK
			test -x "$ROOT/usr/bin/mutter"
			test -x "$ROOT/usr/bin/gdctl"
			test -e "$ROOT/usr/lib/libmutter-$MAJOR.so.0"
			for l in clutter cogl mtk; do
				ls "$ROOT"/usr/lib/mutter-$MAJOR/libmutter-$l-$MAJOR.so.* >/dev/null
			done
			for t in Meta Clutter Cogl Mtk; do
				test -s "$ROOT/usr/lib/mutter-$MAJOR/$t-$MAJOR.typelib"
			done
			readelf -d "$ROOT/usr/lib/libmutter-$MAJOR.so.0" | grep -q 'libeis.so'
			readelf -d "$ROOT/usr/lib/libmutter-$MAJOR.so.0" | grep -q 'libpipewire-0.3'
			readelf -d "$ROOT/usr/lib/libmutter-$MAJOR.so.0" | grep -q 'libcolord'
			strings "$ROOT/usr/lib/libmutter-$MAJOR.so.0" | grep -q '/usr/bin/Xwayland'
			strings "$ROOT/usr/lib/libmutter-$MAJOR.so.0" | grep -q 'org.gnome.Sysprof3.Profiler'
			ls "$ROOT"/usr/share/glib-2.0/schemas/org.gnome.mutter.gschema.xml >/dev/null
			ls "$ROOT"/usr/share/man/man1/gdctl.1* >/dev/null
		
