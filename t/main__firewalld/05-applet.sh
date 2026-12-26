#BLOCK
			test -x "$ROOT/usr/bin/firewall-applet"
			python3 -c 'import ast, sys; ast.parse(open(sys.argv[1]).read())' "$ROOT/usr/bin/firewall-applet"
			grep -q 'from PyQt6 import' "$ROOT/usr/bin/firewall-applet"
			QT_QPA_PLATFORM=offscreen python3 -c 'from PyQt6 import QtCore, QtGui, QtWidgets; from PyQt6.QtGui import QAction; from dbus.mainloop.pyqt6 import DBusQtMainLoop'
			test -f "$ROOT/etc/xdg/autostart/firewall-applet.desktop"
			test -f "$ROOT/etc/firewall/applet.conf"
			ls "$ROOT"/usr/share/man/man1/firewall-applet.1* >/dev/null
		
