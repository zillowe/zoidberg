export VER='6.0.6'
#BLOCK
		export LD_LIBRARY_PATH="$ROOT/usr/lib" GNUPLOT_LIB="$ROOT/usr/share/gnuplot/${VER%.*}"
		gp="$ROOT/usr/bin/gnuplot"
		"$gp" --version | grep -q "gnuplot ${VER%.*}"
		"$gp" -e 'set terminal dumb 40 12; plot sin(x)' | grep -q '\*'
		"$gp" -e 'set terminal pngcairo size 64,48; set output "t1.png"; plot sin(x)'
		"$gp" -e 'set terminal png size 64,48; set output "t2.png"; plot cos(x)'
		"$gp" -e 'set terminal lua tikz; set output "t.tex"; plot x'
		# libcerf: the normalised Voigt profile at its centre, 1/sqrt(2 pi).
		"$gp" -e 'print VP(0, 1, 0)' 2>&1 | grep -q '0.39894'
		for f in t1.png t2.png; do head -c 8 "$f" | od -An -tx1 | grep -q '89 50 4e 47'; done
		grep -q 'tikzpicture' t.tex
		readelf -d "$ROOT/usr/bin/gnuplot_qt" | grep -q 'NEEDED.*libQt6Widgets'
		readelf -d "$ROOT/usr/bin/gnuplot_x11" | grep -q 'NEEDED.*libX11'
		readelf -d "$gp" | grep -q 'NEEDED.*libcaca'
		test -f "$ROOT/usr/share/gnuplot/gnuplot.gih"
		rm -f t1.png t2.png t.tex
	
