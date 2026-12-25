local version = ZOI.VERSION or "5.0.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag in the repository that Arch Linux, Fedora and
-- Gentoo use (EDF publishes MED only as downloads); the hash is the one in
-- Gentoo's Manifest. Nothing is signed.
local sha512 =
	"6ebb06bf403dbe32512a42179a42de3da6f264034fcc143fcb2b780c5d564527656d3ef28ebf25d7bde93a9d2a44df0d10a09d60e6f4720ba9d25719a4e30d37"

-- MED, the mesh and field file format of the Salome platform (built on
-- HDF5), which FreeCAD's finite element workbench needs. Fedora's patches
-- (patches/, also in Arch Linux) let it build with today's HDF5, GCC and
-- CMake.
-- Left out: the Python module and the Fortran library. Upstream's newer 6
-- is not used yet by the distributions compared.
--   main: the library and the tools (mdump, medconforme, medimport)
--   dev:  the headers, the .so links and the CMake package

metadata({
	name = "med",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for reading and writing MED mesh files",
	website = "https://www.salome-platform.org/",
	git = "https://github.com/chennes/med",
	license = "LGPL-3.0-or-later AND GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "EDF R&D",
		website = "https://www.salome-platform.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "mdump", "medconforme", "medimport" },
		dev = {},
	},
	sub_provides = {
		main = { "libmedC.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
				libs = { "libmedC.so.11" },
				hints = { dnf = "med", pacman = "med", apt = "libmedc11t64" },
		},
	},
	tags = { "c", "library", "science", "engineering" },
	sources = {
		{
			url = "https://github.com/chennes/med/archive/refs/tags/v" .. version .. ".tar.gz",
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
					"zoi:@core/gzip",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/sed",
					"zoi:@core/tar",
					"zoi:@main/hdf5:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/hdf5",
				},
				optional = {
					"zoi:@core/tk: the graphical viewer xmdump",
				},
			},
			dev = {
				required = {
					"zoi:@main/hdf5:dev",
					"zoi:@main/med",
				},
			},
		},
	},
})

local src = "med-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libmed*.so",
}

function prepare()
	once.run("prepared", function()
		sh.run([[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/hdf5-1.14.patch"
			patch -Np1 -i "$PKGLUADIR/patches/med-gcc15.patch"
			patch -Np1 -i "$PKGLUADIR/patches/med-cmake43.patch"
			# The CMake package goes to /usr/lib/cmake, as in Arch Linux.
			sed -i 's,share/cmake,lib${LIB_SUFFIX}/cmake,g' CMakeLists.txt
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- Not valid C23 (as in Gentoo).
			"-DCMAKE_C_STANDARD=17",
			"-DCMAKE_SKIP_RPATH=ON",
			"-DMEDFILE_BUILD_PYTHON=OFF",
			"-DMEDFILE_BUILD_TESTS=OFF",
			"-DMEDFILE_INSTALL_DOC=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LESSER")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			readelf -d "$ROOT/usr/lib/libmedC.so.11" | grep -q 'SONAME.*libmedC\.so\.11'
			readelf -d "$ROOT/usr/lib/libmedC.so.11" | grep -q 'NEEDED.*libhdf5\.so'
			test -x "$ROOT/usr/bin/medimport"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/med.h"
			test -f "$ROOT/usr/lib/cmake/medfile-$VER/MEDFileConfig.cmake"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
