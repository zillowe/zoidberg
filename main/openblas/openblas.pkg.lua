local version = ZOI.VERSION or "0.3.34"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v0.3.34 tag; the hash matches Fedora's sources
-- file (SHA512). Arch Linux builds the same tag from git. Upstream signs
-- nothing.
local sha512 =
	"b40b5a3b5062ea196b3e48363db584ef91aef21c61becf4f4d6616ba5e413d770c22445c357d06dcf0992dd4666c18cced44cd5d09d8cb884c0d8f62e6940422"
-- The oldest CPU the library runs on; DYNAMIC_ARCH adds kernels for newer
-- ones, picked at run time.
local target = ({ amd64 = "CORE2", arm64 = "ARMV8" })[SYSTEM.ARCH] or "CORE2"

-- OpenBLAS, the optimised BLAS and LAPACK library, as Arch Linux's openblas
-- pkgbase builds it: one shared library with BLAS, CBLAS, LAPACK (OpenBLAS's
-- bundled netlib copy, built with gfortran) and LAPACKE, kernels for every
-- CPU of the architecture chosen at run time (DYNAMIC_ARCH), OpenMP
-- threading, up to 64 threads, no CPU affinity.
--   main: libopenblas.so.0, its headers (/usr/include/openblas), pkg-config
--         and CMake files [openblas]
--   blas: Arch Linux's blas-openblas: libblas, libcblas, liblapack and
--         liblapacke (and their .pc files) as links to libopenblas, so
--         programs linked with the reference libraries use OpenBLAS.
-- Providers: the reference libraries (@main/lapack, the default, which
-- packages name) and OpenBLAS's blas sub-package ship the same file names
-- (libblas.so.3 and the rest), so they conflict, as Arch Linux's
-- blas-openblas conflicts with blas, cblas, lapack and lapacke. Installing
-- blas swaps the system BLAS/LAPACK for OpenBLAS, on request only: its
-- links are left out of the detected provides, so a library needed by
-- name still resolves to @main/lapack. Packages that want OpenBLAS itself
-- link libopenblas (main).
-- Left off: the 64-bit-integer build (Arch's openblas64 and
-- blas64-openblas, which only Julia uses; @main/lapack leaves its INDEX64
-- build off too). Upstream's tests (BLAS, CBLAS and the utest suite) run in
-- test(), as Arch's check().

metadata({
	name = "openblas",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "An optimized BLAS library based on GotoBLAS2 1.13 BSD",
	website = "https://www.openblas.net/",
	git = "https://github.com/OpenMathLib/OpenBLAS",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Zhang Xianyi, Martin Kroeker and the OpenBLAS contributors",
		website = "https://www.openblas.net/",
	},
	sub_packages = { "main", "blas" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		blas = {},
	},
	sub_provides = {
		main = { "libopenblas.so" },
		blas = {},
	},
	sub_conflicts = {
		blas = { "@main/lapack" },
	},
	-- blas only links the reference libraries' names to libopenblas.
	provides_exclude = {
		"^so:libblas\\.so.*$",
		"^so:libcblas\\.so.*$",
		"^so:liblapack\\.so.*$",
		"^so:liblapacke\\.so.*$",
		"^pkgconfig:(blas|cblas|lapack|lapacke)$",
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
			libs = { "libopenblas.so.0" },
			hints = { dnf = "openblas", pacman = "openblas", apt = "libopenblas0" },
		},
		blas = {
			hints = { pacman = "blas-openblas" },
		},
	},
	tags = { "fortran", "c", "library", "math", "linear-algebra", "blas" },
	sources = {
		{
			url = "https://github.com/OpenMathLib/OpenBLAS/archive/v" .. version .. "/OpenBLAS-" .. version .. ".tar.gz",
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
					"zoi:@core/ninja",
					"zoi:@core/perl",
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
					"zoi:@core/gcc:libgfortran",
					"zoi:@core/gcc:libgomp",
					"zoi:@core/glibc",
				},
			},
			blas = {
				required = {
					"zoi:@main/openblas",
				},
			},
		},
	},
})

local src = "OpenBLAS-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux.
			"-DCMAKE_Fortran_COMPILER=gfortran",
			"-DBUILD_SHARED_LIBS=ON",
			"-DBUILD_TESTING=OFF",
			"-DNO_AFFINITY=ON",
			"-DUSE_OPENMP=1",
			"-DNO_WARMUP=1",
			"-DTARGET=" .. target,
			"-DNUM_THREADS=64",
			"-DDYNAMIC_ARCH=ON",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		cmake.install("build")
	else
		-- As Arch Linux's package_blas-openblas.
		sh.run(
			[[
			mkdir -p "$ROOT/usr/lib/pkgconfig"
			cd "$ROOT/usr/lib"
			so="libopenblas.so.$(echo "$VER" | cut -d. -f1,2)"
			for lib in blas cblas lapack lapacke; do
				ln -s "$so" "lib$lib.so"
				ln -s "$so" "lib$lib.so.3"
				ln -s openblas.pc "pkgconfig/$lib.pc"
			done
		]],
			{ VER = version }
		)
	end
	zlicense(src .. "/LICENSE")
end

local probe = [==[
#include <cblas.h>
#include <lapacke.h>
#include <stdio.h>
#include <string.h>
int main(void) {
	double x[3] = { 1, 2, 3 }, y[3] = { 1, 1, 1 };
	if (cblas_ddot(3, x, 1, y, 1) != 6.0) return 1;
	double a[4] = { 2, 1, 1, 3 }, b[2] = { 3, 5 };
	lapack_int piv[2];
	if (LAPACKE_dgesv(LAPACK_ROW_MAJOR, 2, 1, a, 2, piv, b, 1) != 0) return 2;
	if (!(b[0] > 0.79 && b[0] < 0.81 && b[1] > 1.39 && b[1] < 1.41)) return 3;
	const char *config = openblas_get_config();
	puts(config);
	if (!strstr(config, "DYNAMIC_ARCH")) return 4;
	if (openblas_get_parallel() != 2) return 5; /* 2: OpenMP */
	return 0;
}]==]

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's BLAS, CBLAS and utest suites (Arch Linux's check());
		-- then a dot product through CBLAS and a 2x2 system solved through
		-- LAPACKE, linked against the staged library, which must report
		-- DYNAMIC_ARCH and OpenMP.
		main = [[
			ctest --test-dir build --output-on-failure -j"$(nproc)"
			test -e "$ROOT/usr/lib/libopenblas.so.0"
			test -f "$ROOT/usr/include/openblas/cblas.h"
			test -f "$ROOT/usr/include/openblas/lapacke.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion openblas)" = "$VER"
			printf '%s\n' "$PROBE" > probe.c
			cc probe.c -I"$ROOT/usr/include/openblas" -L"$ROOT/usr/lib" -lopenblas -o probe
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./probe
		]],
		-- The reference libraries' names lead to libopenblas.
		blas = [[
			for lib in blas cblas lapack lapacke; do
				test "$(readlink "$ROOT/usr/lib/lib$lib.so.3")" = "libopenblas.so.$(echo "$VER" | cut -d. -f1,2)"
				test "$(readlink "$ROOT/usr/lib/pkgconfig/$lib.pc")" = openblas.pc
			done
		]],
	}
	sh.run(checks[sub], { VER = version, PROBE = probe })
	return true
end
