local version = ZOI.VERSION or "2.16.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums. Upstream publishes no signature.
local sha512 =
	"05b1df51d792c6136744cba24119fe7f403b25825c4f5d1882cebb26da29f6b323905d5ed350cb91bec372ebd4b9d04b8858867419f0955fdda530c1626a67ed"

-- As Rocky Linux's hwloc, hwloc-libs and hwloc-devel, with Arch Linux's
-- options (plugins). Without lstopo's graphical output (Cairo, X11), which
-- comes with the desktop stack: lstopo-no-graphics draws the topology as text.

metadata({
	name = "hwloc",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Portable Hardware Locality: the topology of CPUs, caches, memory and devices",
	website = "https://www.open-mpi.org/projects/hwloc/",
	git = "https://github.com/open-mpi/hwloc",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Open MPI Project",
		website = "https://www.open-mpi.org/",
	},
	-- main: lstopo-no-graphics and the hwloc-* tools
	-- libs: libhwloc and its plugins
	-- dev: its headers, libhwloc.so, pkg-config file and API manual pages
	sub_packages = { "main", "libs", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"hwloc-annotate",
			"hwloc-bind",
			"hwloc-calc",
			"hwloc-diff",
			"hwloc-distrib",
			"hwloc-gather-cpuid",
			"hwloc-gather-topology",
			"hwloc-info",
			"hwloc-ls",
			"hwloc-patch",
			"hwloc-ps",
			"lstopo-no-graphics",
		},
		libs = {},
		dev = {},
	},
	sub_provides = {
		main = {},
		libs = { "libhwloc.so" },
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
		main = {
			commands = { "lstopo-no-graphics" },
			hints = { dnf = "hwloc", pacman = "hwloc", apt = "hwloc-nox" },
		},
		libs = {
			libs = { "libhwloc.so.15" },
			hints = { dnf = "hwloc-libs", pacman = "hwloc", apt = "libhwloc15" },
		},
	},
	tags = {
		"c",
		"library",
		"cli",
		"hardware",
		"hpc",
	},
	sources = {
		{
			url = "https://download.open-mpi.org/release/hwloc/v" .. version:match("^%d+%.%d+") .. "/hwloc-" .. version .. ".tar.bz2",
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
					"zoi:@core/libpciaccess:dev",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/pkgconf",
					-- libudev
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/glibc",
					"zoi:@core/hwloc:libs",
					"zoi:@core/ncurses",
				},
			},
			libs = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libpciaccess",
					"zoi:@core/libxml2",
					"zoi:@core/systemd:libs",
				},
			},
			dev = {
				required = {
					"zoi:@core/hwloc:libs",
				},
			},
		},
	},
})

local src = "hwloc-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, { "--sbindir=/usr/bin", "--sysconfdir=/etc", "--disable-static", "--enable-plugins", "--disable-cairo", "--disable-gl" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files (as Rocky
	-- Linux's %files lists them); no libtool archives.
	autotools.install(src)
	files.remove({ "usr/lib/*.la", "usr/lib/hwloc/*.la" })
	if sub == "libs" then
		files.keep({ "usr/lib/libhwloc.so.*", "usr/lib/hwloc" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/pkgconfig", "usr/lib/libhwloc.so", "usr/share/man/man3" })
	elseif sub == "main" then
		files.remove({ "usr/lib/libhwloc.so.*", "usr/lib/hwloc", "usr/include", "usr/lib/pkgconfig", "usr/lib/libhwloc.so", "usr/share/man/man3" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- Upstream's tests, once, with the libraries.
	if sub == "libs" then
		sh.run([[make -C "$SRC" check]], { SRC = src })
	end
	local checks = {
		main = [[
			LD_LIBRARY_PATH="$PWD/$SRC/hwloc/.libs" "$ROOT/usr/bin/lstopo-no-graphics" --version | grep -F "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/hwloc.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" hwloc
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
