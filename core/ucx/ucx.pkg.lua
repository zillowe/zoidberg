local version = ZOI.VERSION or "1.23.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball, hashed from a download (Arch Linux builds
-- GitHub's archive of the tag; Gentoo had not reached 1.20.1).
local sha512 =
	"b70f4006518edf8d1acee27b02c98b2f9c9b781f26bdc79944dc7378ca69c30aeaebaa60b78fa7af27fae88e2aa277bfc3e83460a6a577d609deff3b8b14036d"

-- Unified Communication X: as Rocky Linux's ucx and ucx-devel, with Arch
-- Linux's transports (verbs, RC, UD, DC, mlx5) and multithreading, through
-- rdma-core. Without CUDA and ROCm, which Zoidberg does not package.

metadata({
	name = "ucx",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Unified Communication X: a communication framework for high-performance computing",
	website = "https://openucx.org/",
	git = "https://github.com/openucx/ucx",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The UCX project (UCF Consortium)",
		website = "https://openucx.org/",
	},
	-- main: ucx_info, ucx_perftest and ucx_read_profile
	-- libs: libucp, libuct, libucs, libucm and the transport modules
	-- dev: their headers, .so links and pkg-config files
	sub_packages = { "main", "libs", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "ucx_info", "ucx_perftest", "ucx_read_profile" },
		libs = {},
		dev = {},
	},
	sub_provides = {
		main = {},
		libs = {
			"libucm.so",
			"libucp.so",
			"libucs.so",
			"libucs_signal.so",
			"libuct.so",
		},
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		libs = {
			libs = { "libucp.so.0" },
			hints = { dnf = "ucx", pacman = "openucx", apt = "libucx0" },
		},
	},
	tags = { "c", "library", "networking", "hpc" },
	sources = {
		{
			url = "https://github.com/openucx/ucx/releases/download/v" .. version .. "/ucx-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/binutils",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/numactl",
					"zoi:@core/pkgconf",
					"zoi:@core/rdma-core:dev",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/ucx:libs",
				},
			},
			libs = {
				required = {
					"zoi:@core/binutils",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libgomp",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/numactl",
					"zoi:@core/rdma-core:libs",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
			dev = {
				required = {
					"zoi:@core/ucx:libs",
				},
			},
		},
	},
})

local src = "ucx-" .. version

function build()
	once.run("built", function()
		-- As Rocky Linux: a release build (no logging, assertions or
		-- parameter checks); as Arch Linux: its transports and threads.
		-- OpenMP 5.1's name for it: GCC 16 warns about the old one, and
		-- warnings are errors here.
		sh.run([[sed -i 's/pragma omp master/pragma omp masked/' "$SRC"/src/tools/perf/perftest*.c]], { SRC = src })
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--disable-static",
			"--disable-logging",
			"--disable-debug",
			"--disable-assertions",
			"--disable-params-check",
			"--without-java",
			"--without-cuda",
			"--without-rocm",
			"--with-verbs",
			"--with-rc",
			"--with-ud",
			"--with-dc",
			"--with-mlx5-dv",
			"--enable-mt",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files (as Rocky
	-- Linux's %files lists them); no libtool archives.
	autotools.install(src)
	files.remove({ "usr/lib/*.la", "usr/lib/ucx/*.la" })
	if sub == "libs" then
		files.keep({ "usr/lib/libuc*.so.*", "usr/lib/ucx" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/pkgconfig", "usr/lib/libuc*.so" })
	elseif sub == "main" then
		files.remove({ "usr/lib/libuc*.so.*", "usr/lib/ucx", "usr/include", "usr/lib/pkgconfig", "usr/lib/libuc*.so" })
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			LD_LIBRARY_PATH="$PWD/$SRC/src/ucp/.libs:$PWD/$SRC/src/uct/.libs:$PWD/$SRC/src/ucs/.libs:$PWD/$SRC/src/ucm/.libs" \
				"$ROOT/usr/bin/ucx_info" -v | grep -F "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/ucp/api/ucp.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" ucx
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
