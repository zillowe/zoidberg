local version = ZOI.VERSION or "6.12.1"
local sh = REQUIRE("sh")
-- The PyPI source distribution; the hash matches Arch Linux's PKGBUILD
-- (sha256). Upstream does not sign releases.
local sha256 = "17bb18b3ae953ab54b23026291ecea2579b028597b56c281a752c8ed66dd1a58"

-- PyQt6, the Python bindings for Qt 6 (firewalld's tray applet), as Arch
-- Linux builds its python-pyqt6 (sip-build with PyQt-builder against
-- qmake6, C++17, the PEP 484 stubs, the QScintilla API file, the
-- dbus-python main loop, and the Qt Designer and QML plugins). sip-build
-- binds every Qt 6 module it finds; the build has every module Arch Linux
-- builds against: QtCore, QtGui, QtWidgets, QtNetwork, QtDBus, QtSql,
-- QtPrintSupport, QtOpenGL(Widgets), QtXml, QtTest, QtSvg(Widgets),
-- QtQml/QtQuick (with QtQuickWidgets), QtQuick3D, QtHelp and QtDesigner,
-- QtBluetooth and QtNfc, QtMultimedia(Widgets) and QtSpatialAudio,
-- QtPositioning, QtRemoteObjects, QtStateMachine, QtSensors, QtSerialPort,
-- QtTextToSpeech, QtWebChannel and QtWebSockets. The modules beyond
-- qt6-base are optional at run time, as in Arch Linux. PyOpenGL (Arch's
-- build dependency, only for the OpenGL examples) is not packaged and not
-- needed. Upstream has no tests; test() runs the staged bindings on Qt's
-- offscreen platform.

metadata({
	name = "pyqt6",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A set of Python bindings for the Qt6 toolkit",
	website = "https://www.riverbankcomputing.com/software/pyqt/",
	license = "GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Riverbank Computing",
		website = "https://www.riverbankcomputing.com/",
	},
	bins = { "pyuic6", "pylupdate6" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- dozens of large generated C++ modules
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "5h",
	},
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "pyuic6" },
		hints = { dnf = "python3-pyqt6", pacman = "python-pyqt6", apt = "python3-pyqt6" },
	},
	tags = { "python", "qt", "qt6", "bindings", "gui" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/P/PyQt6/pyqt6-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/connectivity:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6-multimedia:dev",
					"zoi:@main/kde/qt6/positioning:dev",
					"zoi:@main/kde/qt6/quick3d:dev",
					"zoi:@main/kde/qt6/remoteobjects:dev",
					"zoi:@main/kde/qt6/scxml:dev",
					"zoi:@main/kde/qt6/sensors:dev",
					"zoi:@main/kde/qt6/serialport:dev",
					"zoi:@main/kde/qt6/shadertools:dev",
					"zoi:@main/kde/qt6-speech:dev",
					"zoi:@main/kde/qt6/svg:dev",
					"zoi:@main/kde/qt6/tools:dev",
					"zoi:@main/kde/qt6/webchannel:dev",
					"zoi:@main/kde/qt6/websockets:dev",
					"zoi:@main/python/dbus-python",
					"zoi:@main/python/pyqt-builder",
					"zoi:@main/python/pyqt6-sip",
					"zoi:@main/python/sip",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/python",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/python/pyqt6-sip",
		},
		optional = {
			"zoi:@main/python/dbus-python: for the dbus-python main loop",
			"zoi:@main/kde/qt6/connectivity: QtBluetooth and QtNfc",
			"zoi:@main/kde/qt6/declarative: QtQml, QtQuick and the QML plugin",
			"zoi:@main/kde/qt6-multimedia: QtMultimedia and QtSpatialAudio",
			"zoi:@main/kde/qt6/positioning: QtPositioning",
			"zoi:@main/kde/qt6/quick3d: QtQuick3D",
			"zoi:@main/kde/qt6/remoteobjects: QtRemoteObjects",
			"zoi:@main/kde/qt6/scxml: QtStateMachine",
			"zoi:@main/kde/qt6/sensors: QtSensors",
			"zoi:@main/kde/qt6/serialport: QtSerialPort",
			"zoi:@main/kde/qt6-speech: QtTextToSpeech",
			"zoi:@main/kde/qt6/svg: QtSvg",
			"zoi:@main/kde/qt6/tools: QtHelp, QtDesigner and the Designer plugin",
			"zoi:@main/kde/qt6/webchannel: QtWebChannel",
			"zoi:@main/kde/qt6/websockets: QtWebSockets",
		},
	},
})

local src = "pyqt6-" .. version

function build()
	-- Arch Linux's sip-build options (qmake6, C++17); make builds the
	-- generated modules. GNU C++17, as Qt itself: strict C++17 has no 128-bit
	-- integer, and QtBluetooth then calls a function Qt was built without.
	sh.run(
		[[
		cd "$SRC"
		CXXFLAGS="${CXXFLAGS:-} -std=gnu++17" sip-build \
			--confirm-license \
			--no-make \
			--qmake=/usr/bin/qmake6 \
			--api-dir /usr/share/qt6/qsci/api/python \
			--pep484-pyi
		# Its warnings are more than a CI log takes.
		make -C build -j"$(nproc)" > make.log 2>&1 || {
			grep -n -m 40 -A 6 ' error: \|^make.*\*\*\*\|Killed' make.log
			tail -n 60 make.log
			exit 1
		}
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		make -C "$SRC/build" INSTALL_ROOT="$ROOT" install
		# As Arch Linux: bytecode is compiled (plain and optimised).
		python -m compileall -q -d / "$ROOT/usr/lib"
		python -O -m compileall -q -d / "$ROOT/usr/lib"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged bindings, overlaid with the installed PyQt6.sip (in the
	-- system's PyQt6 package) and dbus package, on Qt's offscreen platform:
	-- a widget with a layout, a signal and slot, an SVG, a QML component and
	-- the D-Bus main loop; then the tools.
	sh.run(
		[=[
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
	]=],
		{ VER = version }
	)
	return true
end
