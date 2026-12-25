local version = ZOI.VERSION or "1.8.13"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash is the one in Fedora's
-- sources file and Arch Linux's PKGBUILD. Upstream signs nothing.
local sha512 =
	"26562e0120e499920250fb54b1c1a834bcb9229464d7377f02900abae443299c6b28b72519972639a264749b11c9809b04b666473615f727c227553f66f2af8c"

-- Alembic, baked 3D scenes that programs exchange, as Arch Linux builds it:
-- with the old HDF5 files as well as Ogawa. Blender uses it.
--   main: the library and the programs (abcls, abctree, abcconvert, ...)
--   dev:  the headers, the .so link and the CMake package

metadata({
	name = "alembic",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Computer graphics interchange framework",
	website = "http://www.alembic.io/",
	git = "https://github.com/alembic/alembic",
	license = "BSD-3-Clause AND BSL-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Sony Pictures Imageworks and Industrial Light & Magic",
		website = "http://www.alembic.io/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "abcconvert", "abcdiff", "abcecho", "abcechobounds", "abcls", "abcstitcher", "abctree" },
		dev = {},
	},
	sub_provides = {
		main = { "libAlembic.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
				commands = { "abcls" },
				libs = { "libAlembic.so.1.8" },
				hints = { dnf = "alembic-libs", pacman = "alembic", apt = "libalembic1.8" },
		},
	},
	tags = { "c++", "library", "cli", "graphics" },
	sources = {
		{
			url = "https://github.com/alembic/alembic/archive/" .. version .. "/alembic-" .. version .. ".tar.gz",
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
					"zoi:@core/tar",
					"zoi:@core/zlib",
					"zoi:@main/hdf5:dev",
					"zoi:@main/imath:dev",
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
					"zoi:@main/hdf5",
					"zoi:@main/imath",
				},
			},
			dev = {
				required = {
					"zoi:@main/alembic",
					"zoi:@main/hdf5:dev",
					"zoi:@main/imath:dev",
				},
			},
		},
	},
})

local src = "alembic-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libAlembic.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_SKIP_INSTALL_RPATH=ON",
			"-DUSE_HDF5=ON",
			"-DUSE_TESTS=OFF",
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

	zlicense(src .. "/LICENSE.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			for f in "$ROOT"/usr/bin/abc*; do
				if LD_LIBRARY_PATH="$ROOT/usr/lib" ldd "$f" | grep 'not found'; then exit 1; fi
			done
			readelf -d "$ROOT/usr/lib/libAlembic.so.1.8" | grep -q 'SONAME.*libAlembic\.so\.1\.8'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/Alembic/Abc/All.h"
			test -f "$ROOT/usr/lib/cmake/Alembic/AlembicConfig.cmake"
			test -L "$ROOT/usr/lib/libAlembic.so"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
