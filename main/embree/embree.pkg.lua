local version = ZOI.VERSION or "4.5.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash is the one in Fedora's
-- sources file. Upstream signs nothing.
local sha512 =
	"eaa3bb1ea684d23cad954bc1e95c60e82da08fc4dab059001eb346cf891d248a6ec6933983475cc8e92f99484c26c667e4e17fc75cd3cf6516fb04c0efbf0815"

-- Embree, Intel's ray tracing kernels, as Arch Linux builds it: with oneTBB
-- and code for every instruction set up to AVX-512, picked at run time;
-- without the tutorials. The interface for ISPC programs is left out:
-- nothing packaged uses it (Arch and Fedora build it). Godot's lightmapper
-- and occlusion culling (@main/godot) and Blender's Cycles use it.
--   main: the library
--   dev:  the headers, the .so link, the CMake package and the manual pages

metadata({
	name = "embree",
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
	description = "High-performance ray tracing kernels",
	website = "https://www.embree.org/",
	git = "https://github.com/RenderKit/embree",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Intel Corporation",
		website = "https://www.embree.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libembree4.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
				libs = { "libembree4.so.4" },
				hints = { dnf = "embree", pacman = "embree", apt = "libembree4-4" },
		},
	},
	tags = { "c++", "library", "graphics", "ray-tracing" },
	sources = {
		{
			url = "https://github.com/RenderKit/embree/archive/v" .. version .. "/embree-" .. version .. ".tar.gz",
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
					"zoi:@core/ninja",
					"zoi:@main/onetbb:dev",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/python",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/onetbb",
				},
			},
			dev = {
				required = {
					"zoi:@main/embree",
					"zoi:@main/onetbb:dev",
				},
			},
		},
	},
})

local src = "embree-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libembree4.so",
	"usr/share/man",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- Upstream's optimisation (-O3) for the kernels.
			"-DCMAKE_BUILD_TYPE=Release",
			"-DBUILD_TESTING=OFF",
			"-DCMAKE_SKIP_INSTALL_RPATH=ON",
			"-DEMBREE_IGNORE_CMAKE_CXX_FLAGS=OFF",
			"-DEMBREE_ISPC_SUPPORT=OFF",
			"-DEMBREE_MAX_ISA=AVX512SKX",
			"-DEMBREE_TUTORIALS=OFF",
			"-DEMBREE_ZIP_MODE=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	-- Scripts that set paths for an unpacked upstream build; and the
	-- licence, which is installed below.
	sh.run([[
		rm -f "$ROOT"/usr/embree-vars.*
		rm "$ROOT/usr/share/doc/embree4/LICENSE.txt"
	]])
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
		-- The staged library makes a device, which picks the kernels for the
		-- CPU and starts oneTBB.
		main = [[
			python3 -I - "$ROOT/usr/lib/libembree4.so.4" <<'PY'
import ctypes, sys
lib = ctypes.CDLL(sys.argv[1])
lib.rtcNewDevice.restype = ctypes.c_void_p
lib.rtcNewDevice.argtypes = [ctypes.c_char_p]
device = lib.rtcNewDevice(None)
assert device, "no Embree device"
lib.rtcReleaseDevice.argtypes = [ctypes.c_void_p]
lib.rtcReleaseDevice(device)
PY
			readelf -d "$ROOT/usr/lib/libembree4.so.4" | grep -q 'SONAME.*libembree4\.so\.4'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/embree4/rtcore.h"
			test -L "$ROOT/usr/lib/libembree4.so"
			test -f "$ROOT/usr/lib/cmake/embree-$VER/embree-config.cmake"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
