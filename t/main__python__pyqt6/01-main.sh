export VER='6.12.1'
#BLOCK
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		syssite="$(python3 -c 'import sysconfig; print(sysconfig.get_path("platlib"))')"
		ov="$(mktemp -d "$PWD/pyqt6-test.XXXXXX")"
		cp -a "$site/PyQt6" "$ov/"
		ln -s "$syssite"/PyQt6/sip*.so "$ov/PyQt6/"
		cp -a "$syssite/dbus" "$ov/"
		cp -a "$site"/dbus/mainloop/pyqt6*.so "$ov/dbus/mainloop/"
		export PYTHONPATH="$ov" QT_QPA_PLATFORM=offscreen
		python3 - "$VER" <<'PY'
import sys
from PyQt6.QtCore import QObject, pyqtSignal, PYQT_VERSION_STR, QByteArray, QUrl
assert PYQT_VERSION_STR == sys.argv[1], PYQT_VERSION_STR
from PyQt6.QtWidgets import QApplication, QWidget, QVBoxLayout, QLabel
from PyQt6 import (QtDBus, QtSvg, QtNetwork, QtPrintSupport, QtQml, QtQuick, QtDesigner, QtHelp,
                   QtBluetooth, QtMultimedia, QtPositioning, QtRemoteObjects, QtStateMachine, QtSensors,
                   QtSerialPort, QtTextToSpeech, QtWebChannel, QtWebSockets, QtQuick3D, QtOpenGLWidgets)
app = QApplication([])
w = QWidget(); QVBoxLayout(w).addWidget(QLabel('zoi')); w.show(); app.processEvents()
class E(QObject):
    fired = pyqtSignal(int)
got = []
e = E(); e.fired.connect(got.append); e.fired.emit(7)
assert got == [7], got
svg = b'<svg xmlns="http://www.w3.org/2000/svg" width="4" height="4"/>'
assert QtSvg.QSvgRenderer(QByteArray(svg)).isValid()
engine = QtQml.QQmlEngine()
c = QtQml.QQmlComponent(engine)
c.setData(b'import QtQml\nQtObject { property int n: 6 * 7 }', QUrl())
assert c.create().property('n') == 42, c.errorString()
from dbus.mainloop.pyqt6 import DBusQtMainLoop
DBusQtMainLoop(set_as_default=False)
PY
		"$ROOT/usr/bin/pyuic6" --version 2>&1 | grep -F "$VER"
		test -f "$ROOT/usr/share/qt6/qsci/api/python/PyQt6.api"
		test -f "$site/PyQt6/QtCore.pyi"
		rm -rf "$ov"
	
