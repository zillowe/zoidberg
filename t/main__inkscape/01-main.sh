export VER='1.4.4'
#BLOCK
		export LD_LIBRARY_PATH="$ROOT/usr/lib/inkscape"
		export INKSCAPE_DATADIR="$ROOT/usr/share"
		export PYTHONPATH="$ROOT/usr/share/inkscape/extensions"
		export HOME="$(mktemp -d)"
		ink="$ROOT/usr/bin/inkscape"
		"$ink" --version | grep -q "Inkscape $VER"
		cat > zoi.svg <<'EOF'
<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64"><rect id="r" x="8" y="8" width="48" height="48" fill="#ff0000"/><text x="10" y="40" font-family="DejaVu Sans">Zoi</text></svg>
EOF
		xvfb-run -a -s '-nolisten local' "$ink" --export-type=png --export-filename=zoi.png zoi.svg
		xvfb-run -a -s '-nolisten local' "$ink" --export-type=pdf --export-filename=zoi.pdf zoi.svg
		head -c 8 zoi.png | grep -q PNG
		head -c 5 zoi.pdf | grep -q '%PDF'
		xvfb-run -a -s '-nolisten local' "$ink" --pdf-poppler --export-type=svg --export-filename=back.svg zoi.pdf
		grep -q '<svg' back.svg
		xvfb-run -a -s '-nolisten local' "$ink" --export-type=svg --export-extension=org.inkscape.output.scour \
			--export-filename=opt.svg zoi.svg
		grep -q '<rect' opt.svg
		python3 -c 'import inkex; assert inkex.__version__'
		test -f "$ROOT/usr/share/applications/org.inkscape.Inkscape.desktop"
	
