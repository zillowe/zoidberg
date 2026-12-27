local version = ZOI.VERSION or "5.15.11"
local sh = REQUIRE("sh")
-- The PyPI source distribution; the hash matches Alpine Linux's APKBUILD
-- (sha512) and Arch Linux's PKGBUILD (sha256). Upstream does not sign
-- releases.
local sha512 =
	"e52ca215f65dbb035deff042112e26be38b77405a45caebdae3e626ffe6487c88c97c54bfa33cc83d96537daa82b67b7a1c621696538e154e5996714fc063a92"

-- PyQt5, the Python bindings for Qt 5 (hplip's GUI), as Arch Linux builds
-- its python-pyqt5 (sip-build with PyQt-builder, the PEP 484 stubs, the
-- QScintilla API file, the dbus-python main loop, and the Qt Designer and
-- QML plugins). sip-build binds every Qt 5 module it finds: here QtCore,
-- QtGui, QtWidgets, QtNetwork, QtDBus, QtSql, QtPrintSupport, QtOpenGL,
-- QtXml, QtTest, QtSvg, QtQml/QtQuick (with QtQuickWidgets), QtHelp and
-- QtDesigner, QtX11Extras. Arch Linux's QtMultimedia, QtSerialPort,
-- QtTextToSpeech and QtXmlPatterns bindings are not built: their Qt 5
-- modules (qt5-multimedia, qt5-serialport, qt5-speech, qt5-xmlpatterns)
-- are not packaged. PyOpenGL (Arch's optional dependency for OpenGL code)
-- is not packaged either. Upstream has no tests; test() runs the staged
-- bindings on Qt's offscreen platform.

metadata({
	name = "pyqt5",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A set of Python bindings for the Qt5 toolkit",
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
	bins = { "pyuic5", "pyrcc5", "pylupdate5" },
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
		commands = { "pyuic5" },
		hints = { dnf = "python3-qt5", pacman = "python-pyqt5", apt = "python3-pyqt5" },
	},
	tags = { "python", "qt", "qt5", "bindings", "gui" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/P/PyQt5/PyQt5-" .. version .. ".tar.gz",
			sha512 = sha512,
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
					-- QX11Info includes xcb.h.
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@main/kde/qt5/base:dev",
					"zoi:@main/kde/qt5/declarative:dev",
					"zoi:@main/kde/qt5/svg:dev",
					"zoi:@main/kde/qt5-tools:dev",
					"zoi:@main/kde/qt5/x11extras:dev",
					"zoi:@main/python/dbus-python",
					"zoi:@main/python/pyqt-builder",
					"zoi:@main/python/pyqt5-sip",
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
			"zoi:@main/kde/qt5/base",
			"zoi:@main/python/pyqt5-sip",
		},
		optional = {
			"zoi:@main/python/dbus-python: for the dbus-python main loop",
			"zoi:@main/kde/qt5/declarative: QtQml, QtQuick and the QML plugin",
			"zoi:@main/kde/qt5/svg: QtSvg",
			"zoi:@main/kde/qt5-tools: QtHelp, QtDesigner and the Designer plugin",
			"zoi:@main/kde/qt5/x11extras: QtX11Extras",
		},
	},
})

local src = "PyQt5-" .. version

function build()
	-- Arch Linux's sip-build options; make builds the generated modules.
	sh.run(
		[[
		cd "$SRC"
		sip-build \
			--confirm-license \
			--no-make \
			--api-dir /usr/share/qt/qsci/api/python \
			--pep484-pyi
		make -C build -j"$(nproc)"
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		make -C "$SRC/build" INSTALL_ROOT="$ROOT" install
		# As Arch Linux: the Python 2 port of uic is not used; bytecode is
		# compiled (plain and optimised).
		rm -r "$ROOT"/usr/lib/python*/site-packages/PyQt5/uic/port_v2
		python -m compileall -q -d / "$ROOT/usr/lib"
		python -O -m compileall -q -d / "$ROOT/usr/lib"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged bindings, overlaid with the installed PyQt5.sip (in the
	-- system's PyQt5 package) and dbus package, on Qt's offscreen platform:
	-- a widget with a layout, a signal and slot, an SVG and the D-Bus main
	-- loop; then the tools.
	sh.run(
		[=[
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
	]=],
		{ VER = version }
	)
	return true
end
