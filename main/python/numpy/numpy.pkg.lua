local version = ZOI.VERSION or "2.5.5"
local sh = REQUIRE("sh")
-- The release sdist upstream attaches to the v2.5.5 GitHub release (it
-- carries the vendored Meson, Highway, x86-simd-sort, pocketfft, SVML and
-- pythoncapi-compat trees that Arch Linux checks out as git submodules); the
-- hash matches Alpine Linux's APKBUILD (sha512). Upstream signs nothing.
local sha512 =
	"a2a390a834bc9f619fecf099ade86b53866b6b55b599ff577488a2422e67fb18e1bbecc43c49106596e7e195e9bac2516a9b1aefd52b08c69151dd09e0463372"

-- As Arch Linux's python-numpy: a wheel built with meson-python (numpy's
-- vendored Meson) and Cython against the reference CBLAS and LAPACK
-- (@main/lapack), with OpenMP and no CPU baseline beyond the architecture's
-- (the SIMD kernels are dispatched at run time), installed with installer.
-- OpenBLAS, which Arch Linux offers as a faster drop-in BLAS, is not
-- packaged. Upstream's fast test suite runs against the staged package.

metadata({
	name = "numpy",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Fundamental package for array computing with Python",
	website = "https://numpy.org/",
	git = "https://github.com/numpy/numpy",
	-- numpy's own BSD-3-Clause, and the licences of the vendored trees it
	-- ships compiled in (LICENSES_bundled.txt).
	license = "BSD-3-Clause AND 0BSD AND MIT AND Zlib AND CC0-1.0 AND Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The NumPy developers",
		website = "https://numpy.org/",
	},
	bins = { "f2py", "numpy-config" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "f2py" },
		hints = { dnf = "python3-numpy", pacman = "python-numpy", apt = "python3-numpy" },
	},
	tags = { "python", "library", "math", "science", "arrays" },
	sources = {
		{
			url = "https://github.com/numpy/numpy/releases/download/v" .. version .. "/numpy-" .. version .. ".tar.gz",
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
					"zoi:@core/gzip",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/cython",
					"zoi:@core/python/installer",
					"zoi:@core/python/meson-python",
					"zoi:@core/tar",
					"zoi:@main/lapack",
					"zoi:@main/lapack:blas",
					"zoi:@main/lapack:cblas",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libgomp",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/python",
			"zoi:@main/lapack",
			"zoi:@main/lapack:cblas",
		},
	},
	test = {
		required = {
			"zoi:@core/python/hypothesis",
			"zoi:@core/python/pytest",
		},
	},
})

local src = "numpy-" .. version

function build()
	sh.run(
		[[
		cd "$SRC"
		export CFLAGS="$CFLAGS -ffat-lto-objects" CXXFLAGS="$CXXFLAGS -ffat-lto-objects"
		python -m build --wheel --no-isolation \
			-Csetup-args=-Dblas=cblas \
			-Csetup-args=-Dlapack=lapack \
			-Csetup-args=-Denable-openmp=true \
			-Csetup-args=-Dcpu-baseline=NONE
	]],
		{ SRC = src }
	)
end

function package()
	sh.run([[cd "$SRC" && python -m installer --destdir="$ROOT" dist/*.whl]], { SRC = src })
	zlicense(src .. "/LICENSE.txt")
end

local check = [==[
import numpy as np
assert np.__version__ == VER, np.__version__
cfg = np.show_config(mode='dicts')['Build Dependencies']
assert cfg['blas']['name'] == 'cblas', cfg['blas']
assert cfg['lapack']['name'] == 'lapack', cfg['lapack']
a = np.array([[2.0, 1.0], [1.0, 3.0]])
x = np.linalg.solve(a, np.array([3.0, 5.0]))
assert np.allclose(a @ x, [3.0, 5.0])
assert np.allclose(np.fft.ifft(np.fft.fft(np.arange(8.0))).real, np.arange(8.0))]==]

function test()
	-- Upstream's fast test suite against the staged package (Arch Linux
	-- runs numpy.test(), whose result it does not check: here a failure
	-- fails); then the BLAS and LAPACK it was built with.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		cd "$(mktemp -d)"
		PATH="$ROOT/usr/bin:$PATH" PYTHONPATH="$site" python3 -c \
			"import sys, numpy; sys.exit(0 if numpy.test(label='fast') else 1)"
		PYTHONPATH="$site" python3 -c "VER = '$VER'
$CHECK"
		test -x "$ROOT/usr/bin/f2py"
	]=],
		{ VER = version, CHECK = check }
	)
	return true
end
