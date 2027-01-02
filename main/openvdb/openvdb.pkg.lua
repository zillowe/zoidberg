local version = ZOI.VERSION or "14.0.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, pinned by hash. Upstream signs
-- nothing.
local sha512 =
	"d237d36f5dd361c2a8e8ce8c12bde9876e7519b1fada87a3c0424a52a1845a4ef0e0175f84e6c51eb8349ac2dc9b42cf870fa430e809572f8811134717ea6829"

-- OpenVDB, sparse volumes such as smoke and clouds, with NanoVDB's headers
-- for GPUs. As Arch Linux builds it, without the static library, the
-- Python bindings and the documentation. Blosc is a reduced copy in the
-- source, with its symbols renamed; upstream takes no other.
-- OpenUSD (@main/usd) and Blender use it.
--   main: the library and vdb_print
--   dev:  the headers (OpenVDB and NanoVDB), the .so link and the CMake
--         modules

metadata({
	name = "openvdb",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-xlarge-amd64",
			linux = "saas-linux-xlarge-amd64",
		},
		timeout = "3h",
	},
	description = "Sparse volumetric data structure and tools",
	website = "https://www.openvdb.org/",
	git = "https://github.com/AcademySoftwareFoundation/openvdb",
	-- Blosc BSD-3-Clause, with its LZ4 BSD-2-Clause and FastLZ MIT.
	license = "Apache-2.0 AND BSD-3-Clause AND BSD-2-Clause AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The OpenVDB project",
		website = "https://www.openvdb.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "vdb_print" },
		dev = {},
	},
	sub_provides = {
		main = { "libopenvdb.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
				commands = { "vdb_print" },
				libs = { "libopenvdb.so.14.0" },
				hints = { dnf = "openvdb-libs", pacman = "openvdb", apt = "libopenvdb12.0t64" },
		},
	},
	tags = { "c++", "library", "cli", "graphics" },
	sources = {
		{
			url = "https://github.com/AcademySoftwareFoundation/openvdb/archive/v" .. version .. "/openvdb-" .. version .. ".tar.gz",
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
					"zoi:@core/zstd",
					"zoi:@main/imath:dev",
					"zoi:@main/onetbb:dev",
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
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					"zoi:@main/imath",
					"zoi:@main/onetbb",
				},
			},
			dev = {
				required = {
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					"zoi:@main/imath:dev",
					"zoi:@main/onetbb:dev",
					"zoi:@main/openvdb",
				},
			},
		},
	},
})

local src = "openvdb-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libopenvdb.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- Upstream's optimisation (-O3): the library is all inner loops.
			"-DCMAKE_BUILD_TYPE=Release",
			"-DCONCURRENT_MALLOC=None",
			"-DNANOVDB_BUILD_TOOLS=OFF",
			"-DOPENVDB_CORE_STATIC=OFF",
			"-DOPENVDB_ENABLE_RPATH=OFF",
			"-DUSE_IMATH_HALF=ON",
			"-DUSE_NANOVDB=ON",
			"-DUSE_ZSTD=ON",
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

	zlicense(src .. "/LICENSE")
	zlicense(src .. "/ext/blosc/openvdb/ext/blosc/LICENSE.txt", "LICENSE.blosc")
	zlicense(src .. "/ext/blosc/openvdb/ext/blosc/lz4/LICENSE", "LICENSE.lz4")
	zlicense(src .. "/ext/blosc/openvdb/ext/blosc/LICENSES/FASTLZ.txt", "LICENSE.fastlz")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/vdb_print" -version | grep -qF "$VER"
			readelf -d "$ROOT/usr/lib/libopenvdb.so.14.0" | grep -q 'SONAME.*libopenvdb\.so\.14\.0'
			readelf -d "$ROOT/usr/lib/libopenvdb.so.14.0" | grep -q 'NEEDED.*libzstd'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/openvdb/openvdb.h"
			test -f "$ROOT/usr/include/nanovdb/NanoVDB.h"
			test -f "$ROOT/usr/lib/cmake/OpenVDB/FindOpenVDB.cmake"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
