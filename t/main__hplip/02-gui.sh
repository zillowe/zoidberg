#BLOCK
			test -L "$ROOT/usr/bin/hp-toolbox" || test -x "$ROOT/usr/bin/hp-toolbox"
			test -f "$ROOT/usr/share/hplip/toolbox.py"
			test -f "$ROOT/usr/share/hplip/ui5/devmgr5.py"
			ls "$ROOT"/usr/share/applications/*.desktop >/dev/null
			grep -q 'PyQt5' "$ROOT/usr/share/hplip/ui5/devmgr5.py"
		
