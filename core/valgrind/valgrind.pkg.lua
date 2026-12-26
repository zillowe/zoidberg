local version = ZOI.VERSION or "3.28.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest; the release is also checked against its
-- signature.
local sha512 =
	"72cc7a086decbb4b3417bc0adef6d4f0ecc25ce1562bea90c23b4a932dbc0b594f1ab35651446b3d9f04ad9eadd6a4f3afddcdc6e20b057788883a0fd32eb766"
-- Mark J. Wielaard's Ed25519 key (2025), which signed 3.28.1, under the
-- addresses of his older key that Arch Linux lists. Arch's other key, Julian
-- Seward's, is bound with SHA-1 self-signatures, which Zoi's verifier refuses.
local signing_keys = {
	"28FF4B30A88D5523A7E2CBA20376A15C6FFC11CD",
}

-- As Rocky Linux's valgrind and valgrind-devel, with Arch Linux's options,
-- 64-bit only (Parlex has no 32-bit libraries), with the MPI wrapper
-- library (libmpiwrap, built with @core/openmpi's mpicc). glibc keeps the
-- dynamic loader's symbols, which valgrind needs.
--
-- Build cycle: Open MPI build-depends on valgrind:dev (and, through
-- libfabric and rdma-core, on valgrind itself), and this package on Open
-- MPI's mpicc.

-- First build: while true, the build goes without @core/openmpi: no MPI
-- wrapper library (--without-mpicc; see the build cycle above). The
-- dependencies only the full build has are wrapped in full_build_only(...),
-- last in their lists. Set false after the first publish (history rewrite
-- second pass).
local first_build = false

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

metadata({
	name = "valgrind",
	repo = "core",
	version = version,
	revision = "4",
	-- No link-time optimisation, as Arch Linux (options=(!lto)).
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	debug = { sub_package = true },
	description = "Instrumentation framework for dynamic analysis: memory errors, threads, profiling",
	website = "https://valgrind.org/",
	git = "https://sourceware.org/git/valgrind.git",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Julian Seward and the Valgrind developers",
		website = "https://valgrind.org/",
	},
	-- main: valgrind and its tools
	-- dev: the client request headers, pkg-config file and static libraries
	-- for writing tools
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"callgrind_annotate",
			"callgrind_control",
			"cg_annotate",
			"cg_diff",
			"cg_merge",
			"ms_print",
			"valgrind",
			"valgrind-di-server",
			"valgrind-listener",
			"vgdb",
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
		main = {
			commands = { "valgrind" },
			hints = { dnf = "valgrind", pacman = "valgrind", apt = "valgrind" },
		},
	},
	tags = {
		"c",
		"cli",
		"debugging",
		"profiling",
		"development",
	},
	sources = {
		{
			url = "https://sourceware.org/pub/valgrind/valgrind-" .. version .. ".tar.bz2",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/perl",
					-- mpicc, for the MPI wrapper library (libmpiwrap). openmpi
					-- build-depends on valgrind:dev in turn (see the build
					-- cycle at the top).
					full_build_only("zoi:@core/openmpi:dev"),
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/perl",
				},
				optional = {
					"zoi:@core/python: cg_annotate, cg_diff and cg_merge",
					"zoi:@core/openmpi: the MPI wrapper library (libmpiwrap)",
				},
			},
			dev = {
				required = {
					"zoi:@core/valgrind",
				},
			},
		},
	},
})

local src = "valgrind-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--libexecdir=/usr/lib",
			"--enable-only64bit",
			"--enable-lto=yes",
			first_build and "--without-mpicc" or "--with-mpicc=mpicc",
		})
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files (as Rocky
	-- Linux's %files lists them); no libtool archives.
	autotools.install(src)
	if sub == "dev" then
		files.keep({ "usr/include", "usr/lib/pkgconfig", "usr/lib/valgrind/*.a" })
	elseif sub == "main" then
		files.remove({ "usr/include", "usr/lib/pkgconfig", "usr/lib/valgrind/*.a" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			# A program runs under it without errors (as Arch Linux checks).
			"$SRC/vg-in-place" --error-exitcode=1 /bin/true
			VALGRIND_LIB="$ROOT/usr/lib/valgrind" "$ROOT/usr/bin/valgrind" --version | grep -F "$VER"
			if [ "$FIRST_BUILD" = 0 ]; then
				test -e "$ROOT/usr/lib/valgrind/libmpiwrap-amd64-linux.so"
			fi
		]],
		dev = [[
			test -f "$ROOT/usr/include/valgrind/valgrind.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" valgrind
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], {
			SRC = src,
			VER = version,
			FIRST_BUILD = first_build and "1" or "0",
		})
	end
	return true
end
