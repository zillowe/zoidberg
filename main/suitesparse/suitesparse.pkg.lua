local version = ZOI.VERSION or "7.12.2"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Gentoo's Manifest
-- (sha512, SuiteSparse-7.12.2.gh.tar.gz). Upstream signs nothing. (Arch
-- Linux has 7.14.1, but only with a hash of its git checkout; Fedora is
-- at 7.11.0.)
local sha512 =
	"0a7d070c90ef0a55c3ed821edf6567f4a84d5615250898b8fbacad19e1cf53dba199c38369c771465b4149ba5501bf0c1ae1352f29d0fb462fd10ca90e486cfa"

-- SuiteSparse, Tim Davis's sparse matrix libraries (UMFPACK, CHOLMOD, AMD,
-- COLAMD, KLU, SPQR, LDL, BTF, CXSparse, Mongoose, ParU, SPEX, RBio,
-- GraphBLAS and LAGraph), as Arch Linux builds them: every project, shared
-- only (Arch's NSTATIC), with the reference BLAS and LAPACK (Arch's
-- BLA_VENDOR=Generic, @main/lapack), OpenMP, GMP and MPFR (SPEX), and
-- without CUDA. GEGL's seamless-clone and matting operations solve with
-- UMFPACK (GIMP).
-- Split as Arch Linux's suitesparse and suitesparse-graphblas: main (every
-- library but GraphBLAS and LAGraph), graphblas (GraphBLAS and LAGraph),
-- and dev (headers, .so links, CMake packages and pkg-config files of
-- both; Arch keeps them in the library packages).

metadata({
	name = "suitesparse",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A collection of sparse matrix libraries",
	website = "https://people.engr.tamu.edu/davis/suitesparse.html",
	git = "https://github.com/DrTimothyAldenDavis/SuiteSparse",
	license = "LGPL-2.1-or-later AND GPL-2.0-or-later AND Apache-2.0 AND BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Timothy A. Davis and the SuiteSparse contributors",
		website = "https://people.engr.tamu.edu/davis/suitesparse.html",
	},
	sub_packages = { "main", "graphblas", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		graphblas = {},
		dev = {},
	},
	sub_provides = {
		main = { "libumfpack.so", "libcholmod.so", "libamd.so", "libcolamd.so", "libklu.so", "libspqr.so" },
		graphblas = { "libgraphblas.so", "liblagraph.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- GraphBLAS alone generates and compiles thousands of kernels: the
		-- largest runner, with a longer timeout.
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "5h",
	},
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libumfpack.so.6", "libcholmod.so.5" },
			hints = { dnf = "suitesparse", pacman = "suitesparse", apt = "libumfpack6" },
		},
		graphblas = {
			libs = { "libgraphblas.so.10" },
			hints = { dnf = "suitesparse", pacman = "suitesparse-graphblas", apt = "libgraphblas10" },
		},
	},
	tags = { "c", "library", "math", "sparse", "linear-algebra" },
	sources = {
		{
			url = "https://github.com/DrTimothyAldenDavis/SuiteSparse/archive/v"
				.. version
				.. "/SuiteSparse-"
				.. version
				.. ".tar.gz",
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
					"zoi:@core/gmp",
					"zoi:@core/mpfr",
					"zoi:@core/ninja",
					"zoi:@main/lapack",
					"zoi:@main/lapack:blas",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libgomp",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/gmp",
					"zoi:@core/mpfr",
					"zoi:@main/lapack",
					"zoi:@main/lapack:blas",
				},
			},
			graphblas = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libgomp",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/suitesparse",
					"zoi:@main/suitesparse:graphblas",
				},
			},
		},
	},
})

local src = "SuiteSparse-" .. version
local graphblas_files = {
	"usr/lib/libgraphblas.so.*",
	"usr/lib/liblagraph.so.*",
	"usr/lib/liblagraphx.so.*",
}
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
	"usr/lib/lib*.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBLA_VENDOR=Generic",
			"-DBUILD_STATIC_LIBS=OFF",
			"-DSUITESPARSE_USE_CUDA=OFF",
			"-DSUITESPARSE_DEMOS=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(graphblas_files)
	elseif sub == "graphblas" then
		files.keep(graphblas_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged UMFPACK solves a small sparse system (UMFPACK's own
		-- simple demo matrix), and CHOLMOD reports its version.
		main = [[
			cat > umf-test.c <<'EOF'
#include <umfpack.h>
#include <math.h>
int main(void) {
	int n = 5;
	int Ap[] = { 0, 2, 5, 9, 10, 12 };
	int Ai[] = { 0, 1, 0, 2, 4, 1, 2, 3, 4, 2, 1, 4 };
	double Ax[] = { 2., 3., 3., -1., 4., 4., -3., 1., 2., 2., 6., 1. };
	double b[] = { 8., 45., -3., 3., 19. }, x[5];
	void *Symbolic, *Numeric;
	if (umfpack_di_symbolic(n, n, Ap, Ai, Ax, &Symbolic, NULL, NULL) != UMFPACK_OK) return 1;
	if (umfpack_di_numeric(Ap, Ai, Ax, Symbolic, &Numeric, NULL, NULL) != UMFPACK_OK) return 2;
	if (umfpack_di_solve(UMFPACK_A, Ap, Ai, Ax, x, b, Numeric, NULL, NULL) != UMFPACK_OK) return 3;
	for (int i = 0; i < n; i++) if (fabs(x[i] - (i + 1)) > 1e-9) return 4;
	umfpack_di_free_symbolic(&Symbolic);
	umfpack_di_free_numeric(&Numeric);
	return 0;
}
EOF
			# The headers and .so links are in dev.
			cc -o umf-test umf-test.c -I"$SRC/UMFPACK/Include" -I"$SRC/AMD/Include" -I"$SRC/SuiteSparse_config" \
				-L"$ROOT/usr/lib" -Wl,-rpath-link,"$ROOT/usr/lib" -l:libumfpack.so.6 -lm
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./umf-test
			ls "$ROOT"/usr/lib/libcholmod.so.* "$ROOT"/usr/lib/libspqr.so.* "$ROOT"/usr/lib/libspex.so.* >/dev/null
			! ls "$ROOT"/usr/lib/libgraphblas.so* 2>/dev/null
		]],
		graphblas = [[
			ls "$ROOT"/usr/lib/libgraphblas.so.* "$ROOT"/usr/lib/liblagraph.so.* >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/suitesparse/umfpack.h"
			test -f "$ROOT/usr/include/suitesparse/GraphBLAS.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion SuiteSparse_Config)" = "$VER"
			ls "$ROOT"/usr/lib/cmake/UMFPACK/*.cmake >/dev/null
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
