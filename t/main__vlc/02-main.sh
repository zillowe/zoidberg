export SRC='vlc-3.0.24'
export VER='3.0.24'
#BLOCK
			test -f "$ROOT/usr/share/applications/vlc.desktop"
			test -f "$ROOT/usr/share/icons/hicolor/48x48/apps/vlc.png"
			! ls "$ROOT"/usr/lib/vlc/plugins/*/*.so 2>/dev/null
		
