#BLOCK
		test -x "$ROOT/usr/bin/gnome-music"
		site=$(echo "$ROOT"/usr/lib/python3*/site-packages)
		test -f "$site/gnomemusic/application.py"
		python3 -c 'import sys; sys.path.insert(0, sys.argv[1]); import ast, pathlib; [ast.parse(p.read_text()) for p in pathlib.Path(sys.argv[1], "gnomemusic").rglob("*.py")]' "$site"
		ls "$ROOT"/usr/share/org.gnome.Music/*.gresource >/dev/null
		test -f "$ROOT/usr/share/applications/org.gnome.Music.desktop"
		test -f "$ROOT/usr/share/metainfo/org.gnome.Music.metainfo.xml"
		test -f "$ROOT/usr/share/help/C/gnome-music/index.page"
	
