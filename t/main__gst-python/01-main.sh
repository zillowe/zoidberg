#BLOCK
		test -e "$ROOT/usr/lib/gstreamer-1.0/libgstpython.so"
		readelf -d "$ROOT/usr/lib/gstreamer-1.0/libgstpython.so" | grep -q 'libgstreamer-1.0'
		site=$(echo "$ROOT"/usr/lib/python3*/site-packages)
		test -f "$site/gi/overrides/Gst.py"
		ls "$site"/gi/overrides/_gi_gst*.so >/dev/null
		python3 -c '
import sys
sys.path.insert(0, sys.argv[1])
import gi
gi.overrides.__path__.insert(0, sys.argv[1] + "/gi/overrides")
gi.require_version("Gst", "1.0")
from gi.repository import Gst
Gst.init(None)
assert Gst.Fraction(30, 1).num == 30
' "$site"
	
