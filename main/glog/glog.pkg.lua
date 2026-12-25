local version = ZOI.VERSION or "0.7.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash is the one in Fedora's
-- sources file and Gentoo's Manifest. Upstream signs nothing.
local sha512 =
	"2dabac87d44e4fe58beceb31b22be732b47df84c22f1af8c0e7d0f262de939889de1f16025c1256539f2833ef3393bc92034e983aa2886752bb8705801a68630"

-- glog, Google's logging library for C++, as Arch Linux's google-glog, but
-- with the C library's backtraces instead of libunwind's. Ceres Solver
-- (@main/ceres-solver) and Blender use it.
--   main: the library
--   dev:  the headers, the .so link, the CMake package and the pkg-config
--         file

metadata({
	name = "glog",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C++ implementation of the Google logging module",
	website = "https://google.github.io/glog/",
	git = "https://github.com/google/glog",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Google and the glog authors",
		website = "https://google.github.io/glog/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libglog.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
				libs = { "libglog.so.2" },
				hints = { dnf = "glog", pacman = "google-glog", apt = "libglog2" },
		},
	},
	tags = { "c++", "library", "logging" },
	sources = {
		{
			url = "https://github.com/google/glog/archive/v" .. version .. "/glog-" .. version .. ".tar.gz",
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
					"zoi:@main/gflags:dev",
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
					"zoi:@main/gflags",
				},
			},
			dev = {
				required = {
					"zoi:@main/gflags:dev",
					"zoi:@main/glog",
				},
			},
		},
	},
})

local src = "glog-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libglog.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=OFF",
			"-DWITH_PKGCONFIG=ON",
			"-DWITH_UNWIND=none",
		})
		-- Installed as a directory, but only made when libunwind is used.
		sh.run([[mkdir -p build/share/glog/cmake]])
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	sh.run([[rm -rf "$ROOT/usr/share/glog"]])
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			readelf -d "$ROOT/usr/lib/libglog.so.2" | grep -q 'SONAME.*libglog\.so\.2'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/glog/logging.h"
			test -f "$ROOT/usr/lib/cmake/glog/glog-config.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libglog)" = "$VER"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
