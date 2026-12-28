local version = ZOI.VERSION or "26.3"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- The release's source tarball, with the submodules (upstream's
-- build_release.yml adds them; unlike GitHub's archive of the tag); the hash
-- is the one GitHub publishes for the file. Upstream does not sign it.
local sha256 = "8d5dea4fac5c63f26b36516dc2fc202201ec97e162465d302c84543e93f80698"

-- FreeCAD, the parametric 3D CAD program, as Arch Linux builds it: under
-- /usr/lib/freecad, with links in /usr/bin, without LTO. The Coin and Pivy
-- (3D scene library and its Python module) are the release branches that
-- FreeCAD ships and builds by default, not separate packages as in Arch.
-- The mesher Netgen and the point cloud library PCL are off, upstream's
-- default on Linux.

metadata({
	name = "freecad",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "3h",
	},
	description = "Parametric 3D CAD modeller",
	website = "https://www.freecad.org/",
	git = "https://github.com/FreeCAD/FreeCAD",
	-- FreeCAD is LGPL; the others are those of its bundled libraries (Coin,
	-- Pivy, GSL, libE57Format, ...).
	license = "LGPL-2.1-or-later AND LGPL-2.0-or-later AND BSD-3-Clause AND BSL-1.0 AND ISC AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The FreeCAD project",
		website = "https://www.freecad.org/",
	},
	bins = { "FreeCAD", "FreeCADCmd", "fcinfo", "freecad", "freecad-thumbnailer", "freecadcmd" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		commands = { "freecad" },
		hints = { dnf = "freecad", pacman = "freecad", apt = "freecad" },
	},
	tags = { "c++", "python", "cad", "3d", "engineering", "gui" },
	sources = {
		{
			url = "https://github.com/FreeCAD/FreeCAD/releases/download/"
				.. version
				.. "/freecad_source_"
				.. version
				.. ".tar.gz",
			sha256 = sha256,
			-- The tarball has no top directory.
			extract = "FreeCAD-" .. version,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/expat",
					"zoi:@core/fmt",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/gzip",
					"zoi:@core/harfbuzz",
					"zoi:@core/icu",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/lark",
					"zoi:@core/python/packaging",
					"zoi:@core/python/ply",
					"zoi:@core/python/pyyaml",
					"zoi:@core/swig",
					"zoi:@core/tar",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/zlib",
					"zoi:@main/boost:dev",
					"zoi:@main/eigen",
					"zoi:@main/glew:dev",
					"zoi:@main/glu",
					"zoi:@main/kde/pyside6",
					"zoi:@main/kde/pyside6:dev",
					"zoi:@main/kde/pyside6:generator",
					"zoi:@main/kde/pyside6:shiboken6",
					"zoi:@main/kde/pyside6:tools",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/svg:dev",
					"zoi:@main/kde/qt6/tools",
					"zoi:@main/kde/qt6/tools:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/libspnav:dev",
					"zoi:@main/med:dev",
					"zoi:@main/microsoft-gsl",
					"zoi:@main/opencascade:dev",
					"zoi:@main/pugixml:dev",
					"zoi:@main/python/matplotlib",
					"zoi:@main/python/numpy",
					"zoi:@main/python/pillow",
					"zoi:@main/python/pybind11",
					"zoi:@main/vtk:dev",
					"zoi:@main/xerces-c:dev",
					"zoi:@main/yaml-cpp:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/expat",
			"zoi:@core/fmt",
			"zoi:@core/fontconfig",
			"zoi:@core/freetype2",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libgomp",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/harfbuzz",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@core/icu",
			"zoi:@core/python",
			"zoi:@core/python/lark",
			"zoi:@core/python/packaging",
			"zoi:@core/python/pip",
			"zoi:@core/python/ply",
			"zoi:@core/python/pyyaml",
			"zoi:@core/python/typing-extensions",
			"zoi:@core/xorg/libx11",
			"zoi:@core/zlib",
			"zoi:@main/boost",
			"zoi:@main/glew",
			"zoi:@main/glu",
			"zoi:@main/kde/pyside6",
			"zoi:@main/kde/pyside6:shiboken6",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/kde/qt6/svg",
			"zoi:@main/kde/qt6/tools",
			"zoi:@main/libglvnd",
			"zoi:@main/libspnav",
			"zoi:@main/med",
			"zoi:@main/opencascade",
			"zoi:@main/pugixml",
			"zoi:@main/python/defusedxml",
			"zoi:@main/python/matplotlib",
			"zoi:@main/python/numpy",
			"zoi:@main/python/pillow",
			"zoi:@main/vtk",
			"zoi:@main/xerces-c",
			"zoi:@main/yaml-cpp",
		},
		optional = {
			"zoi:@main/graphviz: the dependency graph",
		},
	},
})

local src = "FreeCAD-" .. version

function prepare()
	-- As Arch Linux, for PySide 6.12: the header that is really used.
	sh.run([[sed -i 's/<signalmanager\.h>/<pyobjectwrapper.h>/' "$SRC/src/Gui/PythonWrapper.cpp"]], { SRC = src })
end

function build()
	cmake.configure(src, "build", {
		-- Upstream's optimisation (-O3), as in Arch.
		"-DCMAKE_BUILD_TYPE=Release",
		"-DBUILD_DESIGNER_PLUGIN=ON",
		"-DBUILD_FLAT_MESH=ON",
		"-DCMAKE_INSTALL_BINDIR=/usr/lib/freecad/bin",
		"-DCMAKE_INSTALL_DATADIR=/usr/share/freecad",
		"-DCMAKE_INSTALL_DATAROOTDIR=/usr/share",
		"-DCMAKE_INSTALL_DOCDIR=/usr/share/freecad/doc",
		"-DCMAKE_INSTALL_LIBDIR=/usr/lib/freecad/lib",
		"-DCMAKE_INSTALL_PREFIX=/usr/lib/freecad",
		-- The unit tests need GoogleTest and a display.
		"-DENABLE_DEVELOPER_TESTS=OFF",
		"-DFREECAD_USE_EXTERNAL_COIN_PIVY=OFF",
		"-DINSTALL_TO_SITEPACKAGES=ON",
		"-DPACKAGE_WCURL=https://github.com/FreeCAD/FreeCAD",
		"-DPYTHON_EXECUTABLE=/usr/bin/python",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	sh.run([[
		install -Dm755 "$SRC/src/Tools/fcinfo" -t "$ROOT/usr/bin"
		ln -s ../lib/freecad/bin/FreeCAD "$ROOT/usr/bin/FreeCAD"
		ln -s ../lib/freecad/bin/FreeCAD "$ROOT/usr/bin/freecad"
		ln -s ../lib/freecad/bin/FreeCADCmd "$ROOT/usr/bin/FreeCADCmd"
		ln -s ../lib/freecad/bin/FreeCADCmd "$ROOT/usr/bin/freecadcmd"
		ln -s ../lib/freecad/bin/freecad-thumbnailer "$ROOT/usr/bin/freecad-thumbnailer"
	]], { SRC = src })

	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged FreeCAD as a Python module, without a display: a box has
	-- the right volume, and comes back from a STEP file with it.
	sh.run(
		[[
		export HOME="$(mktemp -d)"
		export LD_LIBRARY_PATH="$ROOT/usr/lib/freecad/lib"
		PYTHONPATH="$ROOT/usr/lib/freecad/lib" python3 - "$HOME/box.step" <<'PY'
import sys
import FreeCAD
import Part
Part.makeBox(1, 2, 3).exportStep(sys.argv[1])
assert abs(Part.read(sys.argv[1]).Volume - 6) < 1e-9
import MeshPart, Fem
PY
		rm -r "$HOME"
		test -x "$ROOT/usr/bin/freecad"
		test -x "$ROOT/usr/bin/freecadcmd"
		test -s "$ROOT/usr/share/applications/org.freecad.FreeCAD.desktop"
		test -d "$ROOT/usr/lib/freecad/Mod/pivy"
	]],
		{ VER = version }
	)
	return true
end
