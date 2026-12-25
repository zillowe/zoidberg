local version = ZOI.VERSION or "131.2.0"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Arch Linux's
-- PKGBUILD (sha256). Upstream signs nothing.
local sha256 = "205a8f6a448ef12b091f8ac6a514b5091bb5f6b0b543431ed75f673116cf5cbf"

-- KISS FFT, a small mixed-radix Fast Fourier Transform library, as Arch
-- Linux builds it: one shared library per sample type (float, double,
-- int16_t, int32_t, and SSE "simd" on x86-64), each with and without
-- OpenMP, with their pkg-config files and CMake package. Arch Linux copies
-- the files by hand; here each build is installed with CMake (the same
-- libraries, headers and CMake package, the pkg-config files in
-- /usr/lib/pkgconfig where upstream puts them). Upstream's tests need
-- FFTW and Python; test() checks the staged files. The library keeps
-- 131.1.0 as its version (upstream did not raise it for 131.2.0).
-- @main/kde/dragon-media-backend uses kissfft-float.
--   main: the libraries
--   dev:  the headers, .so links, CMake package and pkg-config files

metadata({
	name = "kissfft",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A Fast Fourier Transform (FFT) library that tries to Keep it Simple, Stupid",
	website = "https://github.com/mborgerding/kissfft",
	git = "https://github.com/mborgerding/kissfft",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mark Borgerding and the kissfft contributors",
		website = "https://github.com/mborgerding/kissfft",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = {
			"libkissfft-double-openmp.so",
			"libkissfft-double.so",
			"libkissfft-float-openmp.so",
			"libkissfft-float.so",
			"libkissfft-int16_t-openmp.so",
			"libkissfft-int16_t.so",
			"libkissfft-int32_t-openmp.so",
			"libkissfft-int32_t.so",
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
			libs = { "libkissfft-float.so.131" },
			hints = { pacman = "kissfft", apt = "libkissfft-float131" },
		},
	},
	tags = { "c", "library", "fft", "dsp", "math" },
	sources = {
		{
			url = "https://github.com/mborgerding/kissfft/archive/" .. version .. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgomp",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/kissfft",
				},
			},
		},
	},
})

local src = "kissfft-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libkissfft-*.so",
	"usr/lib/pkgconfig",
}
-- The sample types; SSE ("simd") only on x86-64, as Arch Linux.
local types = "float double int16_t int32_t"
if SYSTEM.ARCH == "amd64" then
	types = types .. " simd"
end

function build()
	once.run("built", function()
		sh.run(
			[[
			for t in $TYPES; do
				for omp in OFF ON; do
					cmake -S "$SRC" -B "build-$t-$omp" -G Ninja -DCMAKE_INSTALL_PREFIX=/usr \
						-DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_BUILD_TYPE=None \
						-DCMAKE_C_FLAGS="$CFLAGS -DNDEBUG" \
						-DKISSFFT_DATATYPE="$t" -DKISSFFT_OPENMP="$omp" \
						-DKISSFFT_STATIC=OFF -DKISSFFT_TEST=OFF -DKISSFFT_TOOLS=OFF
					cmake --build "build-$t-$omp" -j"$(nproc)"
				done
			done
		]],
			{ SRC = src, TYPES = types }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run(
		[[
		for t in $TYPES; do
			for omp in OFF ON; do
				DESTDIR="$ROOT" cmake --install "build-$t-$omp"
			done
		done
	]],
		{ TYPES = types }
	)
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			for t in $TYPES; do
				test -e "$ROOT/usr/lib/libkissfft-$t.so.131"
				test -e "$ROOT/usr/lib/libkissfft-$t-openmp.so.131"
			done
			nm -D --defined-only "$ROOT/usr/lib/libkissfft-float.so.131" | grep -q ' kiss_fft_alloc$'
			readelf -d "$ROOT/usr/lib/libkissfft-float-openmp.so.131" | grep -q 'libgomp'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/kissfft/kiss_fft.h"
			test -f "$ROOT/usr/include/kissfft/kiss_fftr.h"
			test -L "$ROOT/usr/lib/libkissfft-float.so"
			test -f "$ROOT/usr/lib/cmake/kissfft/kissfft-config.cmake"
			test -f "$ROOT/usr/lib/cmake/kissfft/kissfft-float-shared-targets.cmake"
			grep -q 'Cflags' "$ROOT/usr/lib/pkgconfig/kissfft-float.pc"
		]],
	}
	sh.run(checks[sub], { TYPES = types })
	return true
end
