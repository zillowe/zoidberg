local version = ZOI.VERSION or "6.12.1"
local files = REQUIRE("files")
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Qt for Python's release tarball (pyside-setup, the one source of PySide6
-- and Shiboken6); the hash matches Fedora's sources file and Gentoo's
-- Manifest (SHA512). Arch Linux builds the same release from the git tag.
-- Qt does not sign its tarballs.
local sha512 =
	"028c76017e1fcb34959259867005fc6e266a1d8c2b7c0337058a62c9e36da1a235c3aca604dceedf12b0e7f198f02b737abc4031f26139d7c963d0d1f6dc9383"

-- PySide6, the official Python bindings of Qt 6, and Shiboken6, the
-- binding generator and runtime module, as Arch Linux builds them (its
-- pyside6 pkgbase): one CMake build of pyside-setup with the NumPy array
-- support, the Qt tool wrappers left out (NO_QT_TOOLS: the Qt tools are
-- @main/kde/qt6/tools), the tests not built, and the setuptools metadata
-- (egg-info) installed so pip and Python build tools see the modules.
-- Bindings are generated for every Qt 6 module that is installed; one
-- that Arch Linux has is not packaged (Qt Canvas Painter), so PySide6 has
-- no module for it.
-- KDE Frameworks and KDE PIM build their Python bindings with it.
-- Split as Arch Linux splits it, with the headers and CMake packages in
-- dev:
--   main:      the PySide6 package and libpyside6 (Arch's pyside6)
--   dev:       PySide6's and Shiboken6's headers, CMake packages,
--              pkg-config files, .so links, and the typesystems and glue
--              code bindings of other libraries build on
--   shiboken6: the shiboken6 module and libshiboken6 (Arch's shiboken6)
--   generator: the shiboken6 generator, its Python package and CMake
--              package (Arch's shiboken6-generator)
--   tools:     pyside6-project, pyside6-deploy, ... and the
--              pyside6-designer wrapper (Arch's pyside6-tools)

metadata({
	name = "pyside6",
	repo = "main/kde",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Enables the use of Qt6 APIs in Python applications",
	website = "https://www.qt.io/qt-for-python",
	git = "https://code.qt.io/pyside/pyside-setup",
	license = "(LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only) AND GPL-3.0-only WITH Qt-GPL-exception-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Qt Company and the Qt Project",
		website = "https://www.qt.io",
	},
	sub_packages = { "main", "dev", "shiboken6", "generator", "tools" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		shiboken6 = {},
		generator = { "shiboken6" },
		tools = { "pyside6-designer" },
	},
	sub_provides = {
		main = {
			"libpyside6.abi3.so",
			"libpyside6qml.abi3.so",
		},
		dev = {},
		shiboken6 = {
			"libshiboken6.abi3.so",
		},
		generator = {},
		tools = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- Bindings for every Qt module, generated through libclang: the
		-- largest runner.
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "5h",
	},
	types = { "source" },
	quiet = { "build" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libpyside6.abi3.so.6.12" },
			hints = { dnf = "python3-pyside6", pacman = "pyside6", apt = "python3-pyside6.qtcore" },
		},
		shiboken6 = {
			libs = { "libshiboken6.abi3.so.6.12" },
			hints = { dnf = "python3-shiboken6", pacman = "shiboken6", apt = "libshiboken6-py3-6.8" },
		},
		generator = {
			hints = { dnf = "shiboken6", pacman = "shiboken6-generator", apt = "shiboken6" },
		},
	},
	tags = { "qt", "qt6", "python", "bindings", "library" },
	sources = {
		{
			url = "https://download.qt.io/official_releases/QtForPython/pyside6/PySide6-"
				.. version
				.. "-src/pyside-setup-everywhere-src-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/llvm",
					"zoi:@core/llvm:clang",
					"zoi:@core/llvm:clang-libs",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@main/python/numpy",
					"zoi:@main/kde/qt6/3d:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/charts:dev",
					"zoi:@main/kde/qt6/connectivity:dev",
					"zoi:@main/kde/qt6/datavis3d:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6-graphs:dev",
					"zoi:@main/kde/qt6/httpserver:dev",
					"zoi:@main/kde/qt6/location:dev",
					"zoi:@main/kde/qt6-multimedia:dev",
					"zoi:@main/kde/qt6/networkauth:dev",
					"zoi:@main/kde/qt6/positioning:dev",
					"zoi:@main/kde/qt6/quick3d:dev",
					"zoi:@main/kde/qt6/remoteobjects:dev",
					"zoi:@main/kde/qt6/scxml:dev",
					"zoi:@main/kde/qt6/sensors:dev",
					"zoi:@main/kde/qt6/serialbus:dev",
					"zoi:@main/kde/qt6/serialport:dev",
					"zoi:@main/kde/qt6/shadertools:dev",
					"zoi:@main/kde/qt6-speech:dev",
					"zoi:@main/kde/qt6/svg:dev",
					"zoi:@main/kde/qt6/tools:dev",
					"zoi:@main/kde/qt6/webchannel:dev",
					"zoi:@main/kde/qt6/webengine:dev",
					"zoi:@main/kde/qt6/websockets:dev",
					"zoi:@main/kde/qt6-webview:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/python",
					"zoi:@main/kde/pyside6:shiboken6",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/declarative",
				},
				optional = {
					"zoi:@main/kde/qt6/3d: Qt3D bindings",
					"zoi:@main/kde/qt6/charts: QtCharts bindings",
					"zoi:@main/kde/qt6/connectivity: QtBluetooth and QtNfc bindings",
					"zoi:@main/kde/qt6/datavis3d: QtDataVisualization bindings",
					"zoi:@main/kde/qt6-graphs: QtGraphs bindings",
					"zoi:@main/kde/qt6/httpserver: QtHttpServer bindings",
					"zoi:@main/kde/qt6/location: QtLocation bindings",
					"zoi:@main/kde/qt6-multimedia: QtMultimedia bindings",
					"zoi:@main/kde/qt6/networkauth: QtNetworkAuth bindings",
					"zoi:@main/kde/qt6/positioning: QtPositioning bindings",
					"zoi:@main/kde/qt6/quick3d: QtQuick3D bindings",
					"zoi:@main/kde/qt6/remoteobjects: QtRemoteObjects bindings",
					"zoi:@main/kde/qt6/scxml: QtScxml bindings",
					"zoi:@main/kde/qt6/sensors: QtSensors bindings",
					"zoi:@main/kde/qt6/serialbus: QtSerialBus bindings",
					"zoi:@main/kde/qt6/serialport: QtSerialPort bindings",
					"zoi:@main/kde/qt6-speech: QtTextToSpeech bindings",
					"zoi:@main/kde/qt6/svg: QtSvg bindings",
					"zoi:@main/kde/qt6/tools: QtHelp, QtUiTools bindings",
					"zoi:@main/kde/qt6/webchannel: QtWebChannel bindings",
					"zoi:@main/kde/qt6/webengine: QtWebEngine bindings",
					"zoi:@main/kde/qt6/websockets: QtWebSockets bindings",
					"zoi:@main/kde/qt6-webview: QtWebView bindings",
					"zoi:@main/python/numpy: NumPy arrays in the bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/pyside6",
					"zoi:@main/kde/pyside6:generator",
					"zoi:@main/kde/pyside6:shiboken6",
					"zoi:@main/kde/qt6/base:dev",
				},
			},
			shiboken6 = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/python",
				},
			},
			generator = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					-- llvm-config: the generator asks it for Clang's own headers.
					"zoi:@core/llvm",
					"zoi:@core/llvm:clang-libs",
					"zoi:@core/llvm:libs",
					"zoi:@core/python",
					"zoi:@main/kde/qt6/base",
				},
			},
			tools = {
				required = {
					"zoi:@core/python",
					"zoi:@main/kde/pyside6",
				},
				optional = {
					"zoi:@main/kde/qt6/tools: pyside6-designer (Qt Designer)",
				},
			},
		},
	},
})

local src = "pyside-setup-everywhere-src-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
	"usr/lib/lib*.so",
	"usr/share/PySide6",
}

function build()
	once.run("built", function()
		sh.run(
			[[
			cmake -S "$SRC" -B build -G Ninja \
				-DCMAKE_INSTALL_PREFIX=/usr \
				-DCMAKE_INSTALL_LIBDIR=lib \
				-DCMAKE_BUILD_TYPE=None \
				-DBUILD_TESTS=OFF \
				-DNO_QT_TOOLS=yes \
				-DNUMPY_INCLUDE_DIR="$(numpy-config --cflags | sed -e 's|-I||')"
			PYTHONPATH="$PWD/build/sources" cmake --build build -j"$(nproc)"
			# The setuptools metadata of the three Python packages, as Arch
			# Linux installs it.
			cd "$SRC"
			export PATH="/usr/lib/qt6/bin:$PATH"
			python setup.py egg_info --build-type=shiboken6
			python setup.py egg_info --build-type=shiboken6-generator
			python setup.py egg_info --build-type=pyside6
		]],
			{ SRC = src }
		)
	end)
end

--- Installs the CMake component `dir` (under build/sources), then its
--- egg-info directory `egg` into site-packages.
local function install(dir, egg)
	cmake.install("build/sources/" .. dir)
	if egg then
		sh.run(
			[[
			sp="$ROOT$(python -c "import sysconfig; print(sysconfig.get_path('platlib'))")"
			install -d "$sp"
			cp -r "$SRC/$EGG" "$sp/"
		]],
			{ SRC = src, EGG = egg }
		)
	end
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "main" then
		install("pyside6", "PySide6.egg-info")
		files.remove(dev_files)
	elseif sub == "dev" then
		install("shiboken6")
		install("pyside6")
		files.keep(dev_files)
	elseif sub == "shiboken6" then
		install("shiboken6", "shiboken6.egg-info")
		-- Of dev_files, all but PySide6's own folder.
		files.remove({ "usr/include", "usr/lib/cmake", "usr/lib/pkgconfig", "usr/lib/lib*.so" })
	elseif sub == "generator" then
		install("shiboken6_generator", "shiboken6_generator.egg-info")
	elseif sub == "tools" then
		install("pyside-tools")
		-- Arch Linux's pyside6-designer wrapper: Qt Designer with
		-- libpython preloaded, so it loads Python custom widgets.
		sh.run([[
			lib="$(python -c "import sysconfig; print(sysconfig.get_config_var('LDLIBRARY'))")"
			install -d "$ROOT/usr/bin"
			printf 'export LD_PRELOAD=%s\nexec designer6 "$@"\n' "$lib" > "$ROOT/usr/bin/pyside6-designer"
			chmod 755 "$ROOT/usr/bin/pyside6-designer"
		]])
	end

	-- Qt's license texts, as Arch Linux installs them.
	sh.run([[install -Dm644 "$SRC"/LICENSES/* -t "$ROOT/usr/share/licenses/pyside6"]], { SRC = src })
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged bindings load in Python, with the shiboken6 module
		-- installed beside the build (another sub-package), and run Qt code.
		main = [[
			sp="$(python -c "import sysconfig; print(sysconfig.get_path('platlib'))")"
			rm -rf test-shiboken
			DESTDIR="$PWD/test-shiboken" cmake --install build/sources/shiboken6 >/dev/null
			export PYTHONPATH="$ROOT$sp:$PWD/test-shiboken$sp"
			export LD_LIBRARY_PATH="$ROOT/usr/lib:$PWD/test-shiboken/usr/lib"
			export QT_QPA_PLATFORM=offscreen
			test -e "$ROOT/usr/lib/libpyside6.abi3.so.${VER%.*}"
			test -d "$ROOT$sp/PySide6.egg-info"
			ls "$ROOT$sp"/PySide6/Qt3DCore.*.so "$ROOT$sp"/PySide6/QtDataVisualization.*.so "$ROOT$sp"/PySide6/QtSerialBus.*.so >/dev/null
			python -c '
import sys
from PySide6 import QtCore, QtGui, QtWidgets, QtQml
import PySide6
assert PySide6.__version__ == sys.argv[1], PySide6.__version__
app = QtWidgets.QApplication([])
assert QtCore.QJsonDocument.fromJson(b"[1, 2]").array().size() == 2
img = QtGui.QImage(4, 4, QtGui.QImage.Format.Format_RGB32)
img.fill(QtGui.QColor("red"))
assert img.pixelColor(1, 1).red() == 255
' "$VER"
			test ! -e "$ROOT/usr/include"
		]],
		shiboken6 = [[
			sp="$(python -c "import sysconfig; print(sysconfig.get_path('platlib'))")"
			test -e "$ROOT/usr/lib/libshiboken6.abi3.so.${VER%.*}"
			PYTHONPATH="$ROOT$sp" LD_LIBRARY_PATH="$ROOT/usr/lib" python -c '
import sys, shiboken6
assert shiboken6.__version__ == sys.argv[1], shiboken6.__version__
' "$VER"
		]],
		generator = [[
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/shiboken6" --version | grep -q "$VER"
			readelf -d "$ROOT/usr/bin/shiboken6" | grep -q 'libclang'
		]],
		dev = [[
			test -f "$ROOT/usr/include/shiboken6/sbkpython.h"
			test -f "$ROOT/usr/include/PySide6/pyside.h"
			test -f "$ROOT/usr/lib/cmake/PySide6/PySide6Config.cmake"
			test -f "$ROOT/usr/lib/cmake/Shiboken6/Shiboken6Config.cmake"
			test -f "$ROOT/usr/share/PySide6/typesystems/typesystem_core.xml"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion pyside6)" = "$VER"
		]],
		tools = [[
			test -x "$ROOT/usr/bin/pyside6-designer"
			grep -q 'exec designer6' "$ROOT/usr/bin/pyside6-designer"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
