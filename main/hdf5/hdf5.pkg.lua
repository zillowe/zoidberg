local version = ZOI.VERSION or "2.3.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball; the hash is the one GitHub publishes for the file.
local sha256 = "83775fe2e37f50d49ad4b18a60a86158fe2641b2473cb209206f8da042aa86bc"

-- HDF5, the scientific data format, with the C++ and the high-level
-- libraries as in Arch Linux. Left out: Fortran, Java and MPI (Arch's
-- hdf5-openmpi), which nothing packaged uses, and szip compression, which
-- needs libaec (files compressed with it cannot be read).
--   main: the libraries and the tools (h5dump, h5ls, ...)
--   dev:  the headers, the .so links, the compiler wrappers (h5cc, ...),
--         the CMake package and the pkg-config files

metadata({
	name = "hdf5",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-large-amd64",
			linux = "saas-linux-large-amd64",
		},
	},
	description = "Library and tools for the HDF5 scientific data format",
	website = "https://www.hdfgroup.org/solutions/hdf5/",
	git = "https://github.com/HDFGroup/hdf5",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The HDF Group",
		website = "https://www.hdfgroup.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "h5copy", "h5diff", "h5dump", "h5import", "h5ls", "h5repack", "h5stat" },
		dev = { "h5cc", "h5c++" },
	},
	sub_provides = {
		main = { "libhdf5.so", "libhdf5_hl.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
				commands = { "h5dump" },
				libs = { "libhdf5.so.320" },
				hints = { dnf = "hdf5", pacman = "hdf5", apt = "hdf5-tools" },
		},
	},
	tags = { "c", "c++", "library", "cli", "science" },
	sources = {
		{
			url = "https://github.com/HDFGroup/hdf5/releases/download/" .. version .. "/hdf5-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/gzip",
					"zoi:@core/ninja",
					"zoi:@core/tar",
					"zoi:@core/zlib",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/pkgconf",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
					"zoi:@main/hdf5",
				},
			},
		},
	},
})

local src = "hdf5-" .. version
local dev_files = {
	"usr/bin/h5*c[c+]*",
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libhdf5*.settings",
	"usr/lib/libhdf5*.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_STATIC_LIBS=OFF",
			"-DBUILD_TESTING=OFF",
			"-DHDF5_BUILD_CPP_LIB=ON",
			"-DHDF5_BUILD_EXAMPLES=OFF",
			"-DHDF5_BUILD_FORTRAN=OFF",
			"-DHDF5_BUILD_HL_LIB=ON",
			"-DHDF5_BUILD_JAVA=OFF",
			"-DHDF5_ENABLE_SZIP_SUPPORT=OFF",
			"-DHDF5_ENABLE_ZLIB_SUPPORT=ON",
			"-DHDF5_INSTALL_CMAKE_DIR=lib/cmake/hdf5",
			"-DHDF5_USE_GNU_DIRS=ON",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	sh.run([[rm -rf "$ROOT/usr/share/LICENSE"]])
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged tools write numbers to a file and read them back.
		-- (Upstream's suite takes longer than the build.)
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			out="$(mktemp -d)"
			printf '1 2 3 4\n' > "$out/in.txt"
			"$ROOT/usr/bin/h5import" "$out/in.txt" -dims 4 -type TEXTIN -size 32 -o "$out/out.h5"
			"$ROOT/usr/bin/h5dump" "$out/out.h5" | grep -q '1, 2, 3, 4'
			rm -r "$out"
			readelf -d "$ROOT/usr/lib/libhdf5.so.320" | grep -q 'NEEDED.*libz\.so'
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/bin/h5cc"
		]],
		dev = [[
			test -f "$ROOT/usr/include/hdf5.h"
			test -f "$ROOT/usr/include/H5Cpp.h"
			test -x "$ROOT/usr/bin/h5cc"
			test -x "$ROOT/usr/bin/h5c++"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion hdf5)" = "$VER"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
