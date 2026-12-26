export VER='5.15.11'
#BLOCK
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		syssite="$(python3 -c 'import sysconfig; print(sysconfig.get_path("platlib"))')"
		ov="$(mktemp -d "$PWD/pyqt5-test.XXXXXX")"
		cp -a "$site/PyQt5" "$ov/"
		ln -s "$syssite"/PyQt5/sip*.so "$ov/PyQt5/"
		cp -a "$syssite/dbus" "$ov/"
		cp -a "$site"/dbus/mainloop/pyqt5*.so "$ov/dbus/mainloop/"
		export PYTHONPATH="$ov" QT_QPA_PLATFORM=offscreen
		python3 - "$VER" <<'PY'
import sys
from PyQt5.QtCore import QObject, pyqtSignal, PYQT_VERSION_STR, QByteArray
assert PYQT_VERSION_STR == sys.argv[1], PYQT_VERSION_STR
from PyQt5.QtWidgets import QApplication, QWidget, QVBoxLayout, QLabel
from PyQt5 import QtDBus, QtSvg, QtNetwork, QtPrintSupport, QtQml, QtX11Extras, QtDesigner, QtHelp
app = QApplication([])
w = QWidget(); QVBoxLayout(w).addWidget(QLabel('zoi')); w.show(); app.processEvents()
class E(QObject):
    fired = pyqtSignal(int)
got = []
e = E(); e.fired.connect(got.append); e.fired.emit(7)
assert got == [7], got
svg = b'<svg xmlns="http://www.w3.org/2000/svg" width="4" height="4"/>'
assert QtSvg.QSvgRenderer(QByteArray(svg)).isValid()
from dbus.mainloop.pyqt5 import DBusQtMainLoop
DBusQtMainLoop(set_as_default=False)
PY
		"$ROOT/usr/bin/pyuic5" --version 2>&1 | grep -F "$VER"
		test -f "$ROOT/usr/share/qt/qsci/api/python/PyQt5.api"
		test -f "$site/PyQt5/QtCore.pyi"
		rm -rf "$ov"
	
