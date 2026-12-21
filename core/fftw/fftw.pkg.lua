local version = ZOI.VERSION or "3.3.11"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums (and Rocky Linux's sha256 of 3.3.11).
-- Upstream publishes no signature.
local sha512 =
	"ca1bf80490dc6955a0ab49b1af05d6658c2ecc0968b3bde5b4af22271e47d30cd38f6f8347e8e6124091b6a17717447942bee95f94ca29574ba71c4d167af351"

-- As Arch Linux builds it: the four precisions (single, double, long double
-- and quad, each its own build of the same source), with threads, OpenMP,
-- Fortran interfaces and MPI (all but quad, which MPI cannot carry), and
-- Arch's optimisation flags. Split as Rocky Linux splits fftw:
--   main: the fftw*-wisdom programs
--   libs: the libraries of every precision, with their thread and OpenMP
--         variants
--   dev:  headers, .so links, pkg-config files, CMake files and the manual
--   mpi:  the MPI libraries (Arch Linux's fftw-openmpi)

metadata({
	name = "fftw",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for computing the discrete Fourier transform (DFT)",
	website = "https://www.fftw.org/",
	git = "https://github.com/FFTW/fftw3",
	-- As Rocky Linux: GPL, with some headers under MIT or BSD terms.
	license = "GPL-2.0-or-later AND MIT AND BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Matteo Frigo and Steven G. Johnson",
		website = "https://www.fftw.org/",
	},
	sub_packages = { "main", "libs", "dev", "mpi" },
	main_subs = { "main" },
	sub_bins = {
		main = { "fftw-wisdom", "fftw-wisdom-to-conf", "fftwf-wisdom", "fftwl-wisdom", "fftwq-wisdom" },
		libs = {},
		dev = {},
		mpi = {},
	},
	sub_provides = {
		main = {},
		libs = {
			"libfftw3.so",
			"libfftw3_omp.so",
			"libfftw3_threads.so",
			"libfftw3f.so",
			"libfftw3f_omp.so",
			"libfftw3f_threads.so",
			"libfftw3l.so",
			"libfftw3l_omp.so",
			"libfftw3l_threads.so",
			"libfftw3q.so",
			"libfftw3q_omp.so",
			"libfftw3q_threads.so",
		},
		dev = {},
		mpi = { "libfftw3_mpi.so", "libfftw3f_mpi.so", "libfftw3l_mpi.so" },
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
			libs = { "libfftw3.so.3", "libfftw3f.so.3" },
			hints = { dnf = "fftw-libs", pacman = "fftw", apt = "libfftw3-double3 libfftw3-single3" },
		},
		mpi = {
			libs = { "libfftw3_mpi.so.3" },
			hints = { dnf = "fftw-openmpi-libs", pacman = "fftw-openmpi", apt = "libfftw3-mpi3" },
		},
	},
	tags = { "c", "fortran", "library", "math", "dsp", "hpc" },
	sources = {
		{
			url = "https://www.fftw.org/fftw-" .. version .. ".tar.gz",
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
					-- the Fortran interfaces
					"zoi:@core/gcc:gcc-fortran",
					"zoi:@core/make",
					"zoi:@core/openmpi:dev",
					"zoi:@core/perl",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/fftw:libs",
					"zoi:@core/glibc",
				},
			},
			libs = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libgomp",
					"zoi:@core/gcc:libquadmath",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/fftw:libs",
				},
			},
			mpi = {
				required = {
					"zoi:@core/fftw:libs",
					"zoi:@core/glibc",
					"zoi:@core/openmpi",
				},
			},
		},
	},
})

local src = "fftw-" .. version
-- The precision builds, each in its own copy of the source.
local precisions = { "single", "double", "long-double", "quad" }

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			for p in single double long-double quad; do
				cp -a "$SRC" "$SRC-$p"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		-- Arch Linux's options and flags.
		sh.run(
			[[
			export F77=gfortran
			export CFLAGS="${CFLAGS:-} -O3 -fomit-frame-pointer -malign-double -fstrict-aliasing -ffast-math"
			common="--prefix=/usr --enable-shared --disable-static --enable-threads --enable-openmp"
			mpilibs="$(mpicc --showme:link)"
			for p in single double long-double quad; do
				case $p in
					single) opts="--enable-mpi --enable-sse --enable-avx --enable-single" ;;
					double) opts="--enable-mpi --enable-sse2 --enable-avx" ;;
					long-double) opts="--enable-mpi --enable-long-double" ;;
					quad) opts="--disable-mpi --enable-quad-precision" ;;
				esac
				(
					cd "$SRC-$p"
					# shellcheck disable=SC2086
					./configure $common $opts MPILIBS="$mpilibs"
					sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
					make -j"$(nproc)"
				)
			done
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Every precision installed into one root, then each sub-package keeps
	-- its files.
	for _, p in ipairs(precisions) do
		sh.run([[make -C "$SRC-$P" DESTDIR="$ROOT" install]], { SRC = src, P = p })
	end
	files.remove({ "usr/lib/*.la" })

	if sub == "main" then
		files.keep({ "usr/bin", "usr/share/man/man1" })
	elseif sub == "libs" then
		files.keep({ "usr/lib/libfftw3*.so.*" })
		files.remove({ "usr/lib/libfftw3*_mpi.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/bin", "usr/share/man/man1", "usr/lib/libfftw3*.so.*" })
	elseif sub == "mpi" then
		files.keep({ "usr/lib/libfftw3*_mpi.so.*" })
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYRIGHT")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "libs" then
		-- Upstream's quick tests of every precision (as Arch Linux's check).
		for _, p in ipairs(precisions) do
			sh.run([[make -C "$SRC-$P/tests" smallcheck]], { SRC = src, P = p })
		end
	elseif sub == "dev" then
		sh.run([[
			test -f "$ROOT/usr/include/fftw3.h"
			test -f "$ROOT/usr/include/fftw3-mpi.h"
			ls "$ROOT"/usr/lib/pkgconfig/fftw3.pc "$ROOT"/usr/lib/pkgconfig/fftw3f.pc
		]])
	elseif sub == "mpi" then
		sh.run([[ls "$ROOT"/usr/lib/libfftw3_mpi.so.3 "$ROOT"/usr/lib/libfftw3f_mpi.so.3 "$ROOT"/usr/lib/libfftw3l_mpi.so.3]])
	end
	return true
end
