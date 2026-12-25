local version = ZOI.VERSION or "0.32.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the 0.32.0 tag; the hash matches Fedora's sources
-- file (sha512; Arch Linux builds 0.33.0 from git, whose checksum is not
-- a tarball's). Upstream signs nothing.
local sha512 =
	"4207570b05deef8e46ca6d8b2dba0d5fd4a02e3bed8ddcc5d950b4404368505d918a6047c716143a56cd38e8e778f62c046b6472d7ff8bc0a71a2ab694bfdd07"

-- OpenJPH, an implementation of High-Throughput JPEG 2000 (HTJ2K, JPEG
-- 2000 Part 15), as Arch Linux builds it: the shared library with its SIMD
-- kernels (SSE to AVX-512, or NEON, chosen at run time), TIFF input and
-- output in the command-line tools. @main/openexr links it for its HTJ2K
-- compression. Left off: upstream's tests (Arch Linux runs them), which download
-- Google Test and a branch of upstream's test codestreams at build time;
-- test() round-trips images through the tools instead. Not built: the
-- Doxygen API reference (Arch Linux's openjph-doc). Split:
--   main: libopenjph.so.0.32, ojph_compress and ojph_expand
--   dev:  the headers, .so link, pkg-config file and CMake package

metadata({
	name = "openjph",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Open-source implementation of High-Throughput JPEG 2000 (HTJ2K, JPEG 2000 Part 15)",
	website = "https://openjph.org/",
	git = "https://github.com/aous72/OpenJPH",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Aous Naman and the OpenJPH contributors",
		website = "https://openjph.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "ojph_compress", "ojph_expand" },
		dev = {},
	},
	sub_provides = {
		main = { "libopenjph.so" },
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
			libs = { "libopenjph.so.0.32" },
			hints = { dnf = "libopenjph", pacman = "openjph", apt = "libopenjph0.32" },
		},
	},
	tags = { "c++", "library", "image", "jpeg2000", "htj2k" },
	sources = {
		{
			url = "https://github.com/aous72/OpenJPH/archive/refs/tags/"
				.. version
				.. "/OpenJPH-"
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
					"zoi:@core/libtiff:dev",
					"zoi:@core/ninja",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libtiff",
				},
			},
			dev = {
				required = {
					"zoi:@main/openjph",
				},
			},
		},
	},
	test = {
		required = {
			-- writes the test images
			"zoi:@core/python",
		},
	},
})

local src = "OpenJPH-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DOJPH_ENABLE_TIFF_SUPPORT=ON",
			"-DOJPH_BUILD_EXECUTABLES=ON",
			"-DOJPH_BUILD_TESTS=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.keep({ "usr/bin", "usr/lib/libopenjph.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libopenjph.so", "usr/lib/pkgconfig", "usr/lib/cmake" })
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- A colour and a grey image round-trip losslessly (reversible
		-- 5/3 wavelet) through ojph_compress and ojph_expand.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			readelf -d "$ROOT/usr/bin/ojph_compress" | grep -q 'NEEDED.*\[libtiff\.so'
			w="$(mktemp -d "$PWD/openjph-test.XXXXXX")"
			python3 -c '
import sys
w, h = 96, 64
d = sys.argv[1]
open(d + "/in.ppm", "wb").write(b"P6\n%d %d\n255\n" % (w, h) + bytes((x * 2 + c * 40 + y) % 256 for y in range(h) for x in range(w) for c in range(3)))
open(d + "/in.pgm", "wb").write(b"P5\n%d %d\n255\n" % (w, h) + bytes((x + y * 3) % 256 for y in range(h) for x in range(w)))
' "$w"
			for ext in ppm pgm; do
				"$ROOT/usr/bin/ojph_compress" -i "$w/in.$ext" -o "$w/$ext.j2c" -reversible true
				test -s "$w/$ext.j2c"
				"$ROOT/usr/bin/ojph_expand" -i "$w/$ext.j2c" -o "$w/out.$ext"
				cmp "$w/in.$ext" "$w/out.$ext"
			done
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/openjph/ojph_codestream.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion openjph)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
