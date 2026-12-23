local version = ZOI.VERSION or "5.0.11"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Arch Linux's sha256sums for the same tarball. Upstream publishes no
-- signature.
local sha256 =
	"e668a3c4acd50c41dc204c8a6dd98a611e0f26af89cf677577fa9be8a2698003"

-- Open MPI as Arch Linux builds it: external hwloc, libevent, PMIx and PRRTE;
-- UCX, UCC and libfabric transports; valgrind's memory checker; Fortran
-- bindings. Split as Rocky Linux splits openmpi and openmpi-devel, with the
-- compiler wrappers (mpicc, mpifort) in main as Arch has them. Without CUDA
-- and ROCm.

metadata({
	name = "openmpi",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Open source Message Passing Interface (MPI) implementation",
	website = "https://www.open-mpi.org/",
	git = "https://github.com/open-mpi/ompi",
	-- As Arch Linux.
	license = "BSD-3-Clause AND LicenseRef-MPICH",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Open MPI Project",
		website = "https://www.open-mpi.org/",
	},
	-- main: mpirun, the compiler wrappers, ompi_info, the OpenSHMEM tools, the
	-- libraries and components
	-- dev: the headers, Fortran modules, .so links, pkg-config files and API
	-- manual pages
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_provides = {
		main = { "libmpi.so", "libmpi_mpifh.so", "libmpi_usempif08.so", "liboshmem.so" },
		dev = {},
	},
	sub_backup = {
		main = {
			"${usrroot}/etc/openmpi/openmpi-mca-params.conf",
			"${usrroot}/etc/openmpi/openmpi-totalview.tcl",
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
			libs = { "libmpi.so.40" },
			commands = { "mpirun" },
			hints = { dnf = "openmpi", pacman = "openmpi", apt = "openmpi-bin" },
		},
	},
	tags = {
		"c",
		"fortran",
		"library",
		"cli",
		"hpc",
		"mpi",
	},
	sources = {
		{
			url = "https://download.open-mpi.org/release/open-mpi/v" .. version:match("^%d+%.%d+") .. "/openmpi-" .. version .. ".tar.bz2",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					-- the Fortran bindings
					"zoi:@core/gcc:gcc-fortran",
					-- gfortran links it.
					"zoi:@core/gcc:libquadmath",
					"zoi:@core/hwloc:dev",
					"zoi:@core/libevent",
					"zoi:@core/libfabric:dev",
					"zoi:@core/make",
					"zoi:@core/openpmix:dev",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/prrte",
					-- prte.h, which configure looks for
					"zoi:@core/prrte:dev",
					"zoi:@core/ucc:dev",
					"zoi:@core/ucx:dev",
					"zoi:@core/valgrind:dev",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libgfortran",
					"zoi:@core/glibc",
					"zoi:@core/hwloc:libs",
					"zoi:@core/libevent",
					"zoi:@core/libfabric:libs",
					"zoi:@core/openpmix:libs",
					"zoi:@core/prrte",
					"zoi:@core/ucc:libs",
					"zoi:@core/ucx:libs",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@core/openmpi",
				},
			},
		},
	},
})

local src = "openmpi-" .. version

function build()
	once.run("built", function()
		sh.run([[printf 'export HOSTNAME=buildhost USER=builduser\n' > .build-env]])
		-- As Arch Linux: the Fortran wrapper flags' name fixed, and no
		-- -I/usr/include in the wrappers.
		sh.run(
			[[
			cd "$SRC"
			sed -i 's|WRAPPER__FCFLAGS|WRAPPER_FCFLAGS|g; s|WRAPPER_EXTRA_FCFLAGS|WRAPPER_FCFLAGS|g' configure
			sed -i 's|"-I/usr/include",||' opal/tools/wrappers/opal_wrapper.c
		]],
			{ SRC = src }
		)
		sh.run(
			[[
			. ./.build-env
			cd "$SRC"
			./configure --prefix=/usr --libdir=/usr/lib --sysconfdir=/etc/openmpi --disable-static \
				--enable-builtin-atomics --enable-memchecker --enable-mpi-fortran=all \
				--enable-pretty-print-stacktrace --with-hwloc=external --with-libevent=external \
				--with-pmix=external --with-prrte=external --with-valgrind --with-ucc=/usr --with-ucx=/usr \
				--with-ofi=/usr
		]],
			{ SRC = src }
		)
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files (as Rocky
	-- Linux's %files lists them); no libtool archives.
	autotools.install(src)
	files.remove({ "usr/lib/*.la", "usr/lib/openmpi/*.la" })
	if sub == "dev" then
		files.keep({ "usr/include", "usr/lib/pkgconfig", "usr/lib/lib*.so", "usr/lib/*.mod", "usr/share/man/man3" })
	elseif sub == "main" then
		files.remove({ "usr/include", "usr/lib/pkgconfig", "usr/lib/lib*.so", "usr/lib/*.mod", "usr/share/man/man3" })
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			. ./.build-env
			make -C "$SRC" check
			LD_LIBRARY_PATH="$PWD/$SRC/ompi/.libs:$PWD/$SRC/opal/.libs" "$ROOT/usr/bin/ompi_info" --version | grep -F "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/mpi.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" ompi
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
