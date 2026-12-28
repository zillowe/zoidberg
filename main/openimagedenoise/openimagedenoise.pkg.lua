local version = ZOI.VERSION or "2.5.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release's source tarball, with the trained networks; the hash is the
-- one in Fedora's sources file and Arch Linux's PKGBUILD. Upstream signs
-- nothing.
local sha512 =
	"fee6ff6d8b0b496965ef805e9aa009a087122e26151ef34e0147d7c60fbb8edffb2492d7d0a02ad66e2dec6fd5bbd788598f453936f155e66a4016d7ed858ee3"
-- The digest GitHub publishes for the file.
local sha256 = "e71fd043a70f1cc80e301d1b90df6c1f536098c4dd94baa612742f6db3369c36"

-- Intel Open Image Denoise, which removes the noise of path tracing, as
-- Arch Linux builds it, but for the CPU only: the CUDA and HIP devices need
-- the vendors' compilers. Blender uses it.
--   main: the libraries, with the trained networks
--   dev:  the headers, the .so link and the CMake package

metadata({
	name = "openimagedenoise",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	-- As Arch Linux: ispc's objects do not mark the targets of indirect jumps.
	build_flags = { cxxflags = { append = "-fcf-protection=none" } },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-large-amd64",
			linux = "saas-linux-large-amd64",
		},
	},
	description = "Denoising library for ray tracing",
	website = "https://www.openimagedenoise.org/",
	git = "https://github.com/RenderKit/oidn",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Intel Corporation",
		website = "https://www.openimagedenoise.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libOpenImageDenoise.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
				libs = { "libOpenImageDenoise.so.2" },
				hints = { dnf = "oidn-libs", pacman = "openimagedenoise", apt = "libopenimagedenoise2" },
		},
	},
	tags = { "c++", "library", "graphics", "ray-tracing" },
	sources = {
		{
			url = "https://github.com/RenderKit/oidn/releases/download/v" .. version .. "/oidn-" .. version .. ".src.tar.gz",
			sha512 = sha512,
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
					"zoi:@core/python",
					"zoi:@core/tar",
					"zoi:@main/ispc",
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
					"zoi:@main/onetbb:dev",
					"zoi:@main/openimagedenoise",
				},
			},
		},
	},
})

local src = "oidn-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libOpenImageDenoise.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- Upstream's optimisation (-O3), as in Arch.
			"-DCMAKE_BUILD_TYPE=Release",
			"-DCMAKE_SKIP_INSTALL_RPATH=ON",
			"-DOIDN_APPS=OFF",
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
	zlicense(src .. "/third-party-programs.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library makes a CPU device, which it loads as a module.
		main = [[
			LD_LIBRARY_PATH="$ROOT/usr/lib" python3 -I - "$ROOT/usr/lib/libOpenImageDenoise.so.2" <<'PY'
import ctypes, sys
lib = ctypes.CDLL(sys.argv[1])
lib.oidnNewDevice.restype = ctypes.c_void_p
for name in ("oidnCommitDevice", "oidnReleaseDevice"):
    getattr(lib, name).argtypes = [ctypes.c_void_p]
lib.oidnGetDeviceError.argtypes = [ctypes.c_void_p, ctypes.c_void_p]
device = lib.oidnNewDevice(1)
assert device, "no CPU device"
lib.oidnCommitDevice(device)
assert lib.oidnGetDeviceError(device, None) == 0
lib.oidnReleaseDevice(device)
PY
			readelf -d "$ROOT/usr/lib/libOpenImageDenoise.so.2" | grep -q 'SONAME.*libOpenImageDenoise\.so\.2'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/OpenImageDenoise/oidn.h"
			test -d "$ROOT/usr/lib/cmake/OpenImageDenoise-$VER"
			test -L "$ROOT/usr/lib/libOpenImageDenoise.so"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
