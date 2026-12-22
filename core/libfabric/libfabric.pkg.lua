local version = ZOI.VERSION or "2.7.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums. Upstream publishes no signature.
local sha512 =
	"1f1614aeb8fac2166ccc0e6dffb9c32704dbff7cbc4988126e5603280fc33f6b65d22cd29ae4fe16516999b5fb44be46b6f6ecd823e2bc2cc586d26242389c9e"

-- OpenFabrics Interfaces: as Rocky Linux's libfabric and libfabric-devel, with
-- the verbs and RDMA CM providers (rdma-core) as Rocky builds them. Without
-- Rocky's PSM and PSM2 (Intel Omni-Path) providers, whose libraries Zoidberg
-- does not package.

metadata({
	name = "libfabric",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Open Fabrics Interfaces: a portable API to high-performance networks",
	website = "https://ofiwg.github.io/libfabric/",
	git = "https://github.com/ofiwg/libfabric",
	license = "BSD-2-Clause OR GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The OpenFabrics Interfaces Working Group",
		website = "https://ofiwg.github.io/libfabric/",
	},
	-- main: fi_info, fi_pingpong and fi_strerror
	-- libs: libfabric.so.1
	-- dev: its headers, libfabric.so, pkg-config file and API manual pages
	sub_packages = { "main", "libs", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "fi_info", "fi_pingpong", "fi_strerror" },
		libs = {},
		dev = {},
	},
	sub_provides = {
		main = {},
		libs = { "libfabric.so" },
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
			libs = { "libfabric.so.1" },
			hints = { dnf = "libfabric", pacman = "libfabric", apt = "libfabric1" },
		},
	},
	tags = { "c", "library", "networking", "hpc" },
	sources = {
		{
			url = "https://github.com/ofiwg/libfabric/releases/download/v" .. version .. "/libfabric-" .. version .. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/libnl",
					"zoi:@core/make",
					"zoi:@core/numactl",
					"zoi:@core/pkgconf",
					"zoi:@core/rdma-core:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libfabric:libs",
				},
			},
			libs = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libnl",
					"zoi:@core/numactl",
					"zoi:@core/rdma-core:libs",
				},
			},
			dev = {
				required = {
					"zoi:@core/libfabric:libs",
				},
			},
		},
	},
})

local src = "libfabric-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files (as Rocky
	-- Linux's %files lists them); no libtool archives.
	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "libs" then
		files.keep({ "usr/lib/libfabric.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/pkgconfig", "usr/lib/libfabric.so", "usr/share/man/man3", "usr/share/man/man7" })
	elseif sub == "main" then
		files.remove({ "usr/lib/libfabric.so.*", "usr/include", "usr/lib/pkgconfig", "usr/lib/libfabric.so", "usr/share/man/man3", "usr/share/man/man7" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- Upstream's unit tests (as Arch Linux's check), once.
	if sub == "libs" then
		sh.run([[make -C "$SRC" test]], { SRC = src })
	end
	local checks = {
		main = [[
			LD_LIBRARY_PATH="$PWD/$SRC/src/.libs" "$ROOT/usr/bin/fi_info" --version | grep -F "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/rdma/fabric.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libfabric
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
