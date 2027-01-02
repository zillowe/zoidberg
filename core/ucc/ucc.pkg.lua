local version = ZOI.VERSION or "1.10.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag, as Arch Linux builds it (upstream publishes no
-- release tarball); hashed from a download, which matches Arch's b2sums.
local sha512 =
	"bc59bcebd6981e3cbf0991e317e0154f4c19e475dd26c5d237afff8698403d30209475f7d3f80e174dc804be2effd50784d04be8559672de06b3efa4ae2fa85e"

-- Unified Collective Communication, over UCX: as Arch Linux's openucc, without
-- CUDA, ROCm, NCCL and RCCL, which Zoidberg does not package, and without its
-- gtest suite (upstream's tests need multiple processes and devices).

metadata({
	name = "ucc",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Unified Collective Communication: collective operations for HPC and AI",
	website = "https://github.com/openucx/ucc",
	git = "https://github.com/openucx/ucc",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The UCX project (UCF Consortium)",
		website = "https://github.com/openucx/ucc",
	},
	-- main: ucc_info
	-- libs: libucc and its components
	-- dev: its headers, libucc.so and pkg-config file
	sub_packages = { "main", "libs", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "ucc_info" },
		libs = {},
		dev = {},
	},
	sub_provides = {
		main = {},
		libs = { "libucc.so" },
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
			libs = { "libucc.so.1" },
			hints = { dnf = "ucc", pacman = "openucc" },
		},
	},
	tags = { "c", "library", "networking", "hpc" },
	sources = {
		{
			url = "https://github.com/openucx/ucc/archive/refs/tags/v" .. version .. ".tar.gz",
			sha512 = sha512,
			name = "ucc-" .. version .. ".tar.gz",
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/ucx:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/ucc:libs",
				},
			},
			libs = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/ucx:libs",
				},
			},
			dev = {
				required = {
					"zoi:@core/ucc:libs",
				},
			},
		},
	},
})

local src = "ucc-" .. version

function build()
	once.run("built", function()
		-- A tag archive: configure is generated first (as Arch Linux).
		sh.run([[cd "$SRC" && ./autogen.sh]], { SRC = src })
		autotools.configure(src, { "--disable-static", "--with-ucx=/usr" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files (as Rocky
	-- Linux's %files lists them); no libtool archives.
	autotools.install(src)
	files.remove({ "usr/lib/*.la", "usr/lib/ucc/*.la" })
	if sub == "libs" then
		files.keep({ "usr/lib/libucc.so.*", "usr/lib/ucc" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/pkgconfig", "usr/lib/libucc.so" })
	elseif sub == "main" then
		files.remove({ "usr/lib/libucc.so.*", "usr/lib/ucc", "usr/include", "usr/lib/pkgconfig", "usr/lib/libucc.so" })
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			LD_LIBRARY_PATH="$PWD/$SRC/src/.libs" "$ROOT/usr/bin/ucc_info" -v
		]],
		dev = [[
			test -f "$ROOT/usr/include/ucc/api/ucc.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" ucc
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
