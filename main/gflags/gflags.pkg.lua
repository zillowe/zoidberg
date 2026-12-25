local version = ZOI.VERSION or "2.3.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag. Upstream signs nothing and no other
-- distribution has this release yet: the hash was computed from the file.
local sha512 =
	"fb8d90848ff846d0e67d3b8381699c9f0a0ea88ab77f1bd84beffc1c23639a676238cbdb27542cbe91e30dfd7e1624556a49386eac25bd5a0ef5317ed662019e"

-- gflags, command line flags for C++ programs, as Arch Linux builds it,
-- without the static libraries. glog (@main/glog), Ceres Solver
-- (@main/ceres-solver) and Blender use it.
--   main: the libraries, with and without threads
--   dev:  the headers, the .so links, the CMake package, the pkg-config
--         file and the shell completion helper

metadata({
	name = "gflags",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Command line flags processing for C++",
	website = "https://gflags.github.io/gflags/",
	git = "https://github.com/gflags/gflags",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The gflags authors",
		website = "https://gflags.github.io/gflags/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = { "gflags_completions.sh" },
	},
	sub_provides = {
		main = { "libgflags.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
				libs = { "libgflags.so.2.3" },
				hints = { dnf = "gflags", pacman = "gflags", apt = "libgflags2.2" },
		},
	},
	tags = { "c++", "library" },
	sources = {
		{
			url = "https://github.com/gflags/gflags/archive/v" .. version .. "/gflags-" .. version .. ".tar.gz",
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
				},
			},
			dev = {
				required = {
					"zoi:@core/bash",
					"zoi:@main/gflags",
				},
			},
		},
	},
})

local src = "gflags-" .. version
local dev_files = {
	"usr/bin",
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libgflags.so",
	"usr/lib/libgflags_nothreads.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_SHARED_LIBS=ON",
			"-DBUILD_STATIC_LIBS=OFF",
			"-DBUILD_TESTING=OFF",
			"-DREGISTER_INSTALL_PREFIX=OFF",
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

	zlicense(src .. "/COPYING.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			readelf -d "$ROOT/usr/lib/libgflags.so.2.3" | grep -q 'SONAME.*libgflags\.so\.2\.3'
			test ! -e "$ROOT/usr/include"
			test -e "$ROOT/usr/lib/libgflags_nothreads.so.2.3"
		]],
		dev = [[
			test -f "$ROOT/usr/include/gflags/gflags.h"
			test -f "$ROOT/usr/lib/cmake/gflags/gflags-config.cmake"
			test -L "$ROOT/usr/lib/libgflags.so"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
