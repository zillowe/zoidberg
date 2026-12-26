export VER='2.5.33'
export SRC='libgphoto2-2.5.33'
#BLOCK
			test -s "$ROOT/usr/share/doc/libgphoto2/libgphoto2-api.html/index.html"
			# Graphviz's graphs (and their legend).
			find "$ROOT/usr/share/doc/libgphoto2" -name '*__incl.*' -o -name 'graph_legend*' | grep -q .
		
