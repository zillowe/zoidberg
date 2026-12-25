local version = ZOI.VERSION or "9.7.3"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball; the hash is the one in Arch Linux's PKGBUILD.
-- Upstream signs nothing.
local sha256 = "2077156a0464382b36e88cf105e8ac82117ac65ea7dc317c05e70480a28df27d"

-- VTK, the Visualization Toolkit, with its Python module: the modules
-- upstream builds by default, but for a few file readers (see below). Arch
-- Linux builds all of them, which takes about twenty more libraries (GDAL,
-- OpenVDB, OSPRay, ...), MPI, Java, Qt and Tk; FreeCAD (@main/freecad), the
-- reason for the package, needs none.
--
-- The system's libraries are used where they are packaged. HDF5 has to be
-- the system's: FreeCAD loads it through @main/med too, and two versions
-- in one process clash. It is found as in Arch, with CMake's own FindHDF5.
-- The readers for NetCDF, MINC, Exodus and IOSS files are left out:
-- they need the netCDF 4.9.3 in VTK's source, and netCDF works with HDF5 2
-- only since 4.10.0. Bring them back with VTK's update of it, or with a
-- netCDF package.
--   main: the libraries and the Python module (vtk, vtkmodules)
--   dev:  the headers, the .so links, the CMake package, the wrapping
--         tools and vtkpython

metadata({
	name = "vtk",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "3h",
	},
	description = "Toolkit for 3D graphics, image processing and visualization",
	website = "https://vtk.org/",
	git = "https://gitlab.kitware.com/vtk/vtk",
	-- VTK is BSD; the others are those of its bundled libraries.
	license = "BSD-3-Clause AND Apache-2.0 AND BSL-1.0 AND MIT AND MPL-2.0 AND Zlib",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kitware, Inc.",
		website = "https://www.kitware.com/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = { "vtkpython", "vtkWrapPython" },
	},
	sub_provides = {
		main = { "libvtkCommonCore.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
				hints = { dnf = "vtk", pacman = "vtk", apt = "libvtk9.5" },
		},
	},
	tags = { "c++", "python", "library", "graphics", "visualization", "science" },
	sources = {
		{
			url = "https://www.vtk.org/files/release/9.7/VTK-" .. version .. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/gzip",
					"zoi:@core/jsoncpp",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libogg:dev",
					"zoi:@core/libpng",
					"zoi:@core/libtheora:dev",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libxml2",
					"zoi:@core/lz4",
					"zoi:@core/ninja",
					"zoi:@core/nlohmann-json",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/sed",
					"zoi:@core/sqlite",
					"zoi:@core/tar",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcursor:dev",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@main/eigen",
					"zoi:@main/hdf5:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/libharu:dev",
					"zoi:@main/pugixml:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/expat",
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/jsoncpp",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libogg",
					"zoi:@core/libpng",
					"zoi:@core/libtheora",
					"zoi:@core/libtiff",
					"zoi:@core/libxml2",
					"zoi:@core/lz4",
					"zoi:@core/python",
					"zoi:@core/sqlite",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxcursor",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@main/hdf5",
					"zoi:@main/libglvnd",
					"zoi:@main/libharu",
					"zoi:@main/pugixml",
				},
				optional = {
					"zoi:@main/python/matplotlib: mathematical text",
					"zoi:@main/python/numpy: vtkmodules.util.numpy_support",
				},
			},
			dev = {
				required = {
					"zoi:@core/expat",
					"zoi:@core/freetype2",
					"zoi:@core/jsoncpp",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libogg:dev",
					"zoi:@core/libpng",
					"zoi:@core/libtheora:dev",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libxml2",
					"zoi:@core/lz4",
					"zoi:@core/nlohmann-json",
					"zoi:@core/sqlite",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcursor:dev",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@main/eigen",
					"zoi:@main/hdf5:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/libharu:dev",
					"zoi:@main/pugixml:dev",
					"zoi:@main/vtk",
				},
			},
		},
	},
})

local src = "VTK-" .. version
local dev_files = {
	"usr/bin",
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libvtk*.so",
}

function prepare()
	once.run("prepared", function()
		sh.run([[
			cd "$SRC"
			rm CMake/patches/99/FindHDF5.cmake
			sed -i '/FindHDF5/d' CMake/vtkInstallCMakePackage.cmake
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- Upstream's optimisation (-O3), as in Arch.
			"-DCMAKE_BUILD_TYPE=Release",
			"-DBUILD_SHARED_LIBS=ON",
			"-DCMAKE_INSTALL_LICENSEDIR=share/licenses/vtk",
			"-DCMAKE_SKIP_INSTALL_RPATH=ON",
			"-DHDF5_CXX_COMPILER_EXECUTABLE=h5hlc++",
			"-DHDF5_C_COMPILER_EXECUTABLE=h5hlcc",
			"-DHDF5_NO_FIND_PACKAGE_CONFIG_FILE=ON",
			"-DVTK_BUILD_TESTING=OFF",
			"-DVTK_ENABLE_REMOTE_MODULES=OFF",
			"-DVTK_LEGACY_REMOVE=ON",
			"-DVTK_MODULE_ENABLE_VTK_IOExodus=NO",
			"-DVTK_MODULE_ENABLE_VTK_IOIOSS=NO",
			"-DVTK_MODULE_ENABLE_VTK_IOMINC=NO",
			"-DVTK_MODULE_ENABLE_VTK_IONetCDF=NO",
			"-DVTK_PYTHON_VERSION=3",
			"-DVTK_VERSIONED_INSTALL=OFF",
			"-DVTK_WRAP_PYTHON=ON",
			-- The system's libraries.
			"-DVTK_MODULE_USE_EXTERNAL_VTK_eigen=ON",
			"-DVTK_MODULE_USE_EXTERNAL_VTK_expat=ON",
			"-DVTK_MODULE_USE_EXTERNAL_VTK_freetype=ON",
			"-DVTK_MODULE_USE_EXTERNAL_VTK_hdf5=ON",
			"-DVTK_MODULE_USE_EXTERNAL_VTK_jpeg=ON",
			"-DVTK_MODULE_USE_EXTERNAL_VTK_jsoncpp=ON",
			"-DVTK_MODULE_USE_EXTERNAL_VTK_libharu=ON",
			"-DVTK_MODULE_USE_EXTERNAL_VTK_libxml2=ON",
			"-DVTK_MODULE_USE_EXTERNAL_VTK_lz4=ON",
			"-DVTK_MODULE_USE_EXTERNAL_VTK_lzma=ON",
			"-DVTK_MODULE_USE_EXTERNAL_VTK_nlohmannjson=ON",
			"-DVTK_MODULE_USE_EXTERNAL_VTK_ogg=ON",
			"-DVTK_MODULE_USE_EXTERNAL_VTK_png=ON",
			"-DVTK_MODULE_USE_EXTERNAL_VTK_pugixml=ON",
			"-DVTK_MODULE_USE_EXTERNAL_VTK_sqlite=ON",
			"-DVTK_MODULE_USE_EXTERNAL_VTK_theora=ON",
			"-DVTK_MODULE_USE_EXTERNAL_VTK_tiff=ON",
			"-DVTK_MODULE_USE_EXTERNAL_VTK_zlib=ON",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	-- As Arch Linux: byte code, which the CMake build does not make, and no
	-- CMake modules for versions of CMake older than ours.
	sh.run([[
		python -m compileall -q -o 0 -o 1 -s "$ROOT" "$ROOT"/usr/lib/python3*/site-packages
		rm -rf "$ROOT"/usr/lib/cmake/vtk/patches/3.*
	]])
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/Copyright.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged Python module makes a sphere and writes it to a file, and
		-- the reader gets the same sphere back.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			export PYTHONPATH="$(echo "$ROOT"/usr/lib/python3*/site-packages)"
			out="$(mktemp -d)"
			python3 - "$VER" "$out/sphere.vtp" <<'PY'
import sys
from vtkmodules.vtkCommonCore import vtkVersion
from vtkmodules.vtkFiltersSources import vtkSphereSource
from vtkmodules.vtkIOXML import vtkXMLPolyDataReader, vtkXMLPolyDataWriter
assert vtkVersion.GetVTKVersion() == sys.argv[1]
sphere = vtkSphereSource()
writer = vtkXMLPolyDataWriter()
writer.SetInputConnection(sphere.GetOutputPort())
writer.SetFileName(sys.argv[2])
assert writer.Write() == 1
reader = vtkXMLPolyDataReader()
reader.SetFileName(sys.argv[2])
reader.Update()
points = reader.GetOutput().GetNumberOfPoints()
assert points == sphere.GetOutput().GetNumberOfPoints() > 0
import vtkmodules.vtkIOHDF, vtkmodules.vtkRenderingOpenGL2
PY
			rm -r "$out"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/vtk/vtkVersion.h"
			test -f "$ROOT/usr/lib/cmake/vtk/vtk-config.cmake"
			test -L "$ROOT/usr/lib/libvtkCommonCore.so"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
