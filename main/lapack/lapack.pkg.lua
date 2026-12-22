local version = ZOI.VERSION or "3.12.1"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v3.12.1 tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Arch Linux builds the same tag from git. Upstream signs
-- nothing.
local sha512 =
	"9749976d773830eb635498611c7f1247af8dece23fe8c08446243aa39bdcc20dd35fdc670345643cd1ec6828e379d5c2152009817e0b486c10fd89a06602e0fb"

-- As Arch Linux's lapack pkgbase: the reference (netlib) BLAS, CBLAS,
-- LAPACK and LAPACKE as shared libraries, with LAPACKE's tmglib helpers.
-- Split as Arch Linux splits it (each with its headers, pkg-config and CMake
-- files, as Arch):
--   main:    liblapack [lapack]
--   blas:    libblas, the Fortran BLAS [blas]
--   cblas:   libcblas, BLAS's C interface [cblas]
--   lapacke: liblapacke, LAPACK's C interface, and lapack.h [lapacke]
-- Left off: the 64-bit-integer (INDEX64) builds (Arch's blas64, cblas64,
-- lapack64 and lapacke64, which only Julia uses) and the Doxygen manual
-- pages (lapack-doc). Upstream's tests are built and run (Arch Linux
-- builds without them).

metadata({
	name = "lapack",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Linear Algebra PACKage (the netlib reference implementation)",
	website = "https://www.netlib.org/lapack/",
	git = "https://github.com/Reference-LAPACK/lapack",
	license = "BSD-3-Clause-Open-MPI",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The University of Tennessee, UC Berkeley, UC Denver and NAG",
		website = "https://www.netlib.org/lapack/",
	},
	sub_packages = { "main", "blas", "cblas", "lapacke" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		blas = {},
		cblas = {},
		lapacke = {},
	},
	sub_provides = {
		main = { "liblapack.so" },
		blas = { "libblas.so" },
		cblas = { "libcblas.so" },
		lapacke = { "liblapacke.so" },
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
			libs = { "liblapack.so.3" },
			hints = { dnf = "lapack", pacman = "lapack", apt = "liblapack3" },
		},
		blas = {
			libs = { "libblas.so.3" },
			hints = { dnf = "blas", pacman = "blas", apt = "libblas3" },
		},
		cblas = {
			libs = { "libcblas.so.3" },
			hints = { pacman = "cblas" },
		},
		lapacke = {
			libs = { "liblapacke.so.3" },
			hints = { pacman = "lapacke", apt = "liblapacke" },
		},
	},
	tags = { "fortran", "c", "library", "math", "linear-algebra" },
	sources = {
		{
			url = "https://github.com/Reference-LAPACK/lapack/archive/v" .. version .. "/lapack-v" .. version .. ".tar.gz",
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
					"zoi:@core/gcc:gcc-fortran",
					-- gfortran links it.
					"zoi:@core/gcc:libquadmath",
					"zoi:@core/ninja",
					"zoi:@core/python",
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
					"zoi:@main/lapack:blas",
				},
			},
			blas = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libgfortran",
					"zoi:@core/glibc",
				},
			},
			cblas = {
				required = {
					"zoi:@core/glibc",
					"zoi:@main/lapack:blas",
				},
			},
			lapacke = {
				required = {
					"zoi:@core/glibc",
					"zoi:@main/lapack",
				},
			},
		},
	},
})

local src = "lapack-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_SKIP_RPATH=ON",
			"-DBUILD_SHARED_LIBS=ON",
			"-DBUILD_TESTING=ON",
			"-DCMAKE_Fortran_COMPILER=gfortran",
			"-DLAPACKE_WITH_TMG=ON",
			"-DCBLAS=ON",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- As Arch Linux's package_lapack: everything, without the other
		-- libraries and the headers.
		cmake.install("build")
		sh.run([[
			cd "$ROOT/usr/lib"
			rm -r libblas.* libcblas.* liblapacke.*
			rm -r pkgconfig/blas.* pkgconfig/cblas.* pkgconfig/lapacke.*
			rm -r cmake/cblas* cmake/lapacke*
			rm -r "$ROOT/usr/include"
		]])
	else
		local dirs = { blas = "BLAS", cblas = "CBLAS", lapacke = "LAPACKE" }
		cmake.install("build/" .. dirs[sub])
	end
	zlicense(src .. "/LICENSE")
end

local cblas_probe = [==[
#include <cblas.h>
#include <lapacke.h>
int main(void) {
	double x[3] = { 1, 2, 3 }, y[3] = { 1, 1, 1 };
	if (cblas_ddot(3, x, 1, y, 1) != 6.0) return 1;
	double a[4] = { 2, 1, 1, 3 }, b[2] = { 3, 5 };
	lapack_int piv[2];
	if (LAPACKE_dgesv(LAPACK_ROW_MAJOR, 2, 1, a, 2, piv, b, 1) != 0) return 2;
	return (b[0] > 0.79 && b[0] < 0.81 && b[1] > 1.39 && b[1] < 1.41) ? 0 : 3;
}]==]

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's test programs (BLAS, CBLAS, LAPACK and LAPACKE).
		main = [[
			LD_LIBRARY_PATH="$PWD/build/lib" ctest --test-dir build --output-on-failure -j"$(nproc)"
			test -e "$ROOT/usr/lib/liblapack.so.3"
			test ! -e "$ROOT/usr/lib/libblas.so.3"
			# Upstream's 3.12.1 still calls itself 3.12.0 there.
			grep -q "^Version: ${VER%.*}\." "$ROOT/usr/lib/pkgconfig/lapack.pc"
		]],
		blas = [[
			test -e "$ROOT/usr/lib/libblas.so.3"
			pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --exists blas
		]],
		cblas = [[
			test -e "$ROOT/usr/lib/libcblas.so.3"
			test -f "$ROOT/usr/include/cblas.h"
		]],
		-- A dot product through CBLAS and a 2x2 system solved through
		-- LAPACKE, linked against the build's libraries (liblapacke needs
		-- libtmglib, which the linker looks for).
		lapacke = [[
			test -e "$ROOT/usr/lib/liblapacke.so.3"
			test -f "$ROOT/usr/include/lapacke.h"
			printf '%s\n' "$PROBE" > probe.c
			cc probe.c -I"$SRC/CBLAS/include" -Ibuild/include -I"$SRC/LAPACKE/include" \
				-Lbuild/lib -Wl,-rpath-link,build/lib -llapacke -llapack -lcblas -lblas -o probe
			LD_LIBRARY_PATH="$PWD/build/lib" ./probe
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version, PROBE = cblas_probe })
	return true
end
