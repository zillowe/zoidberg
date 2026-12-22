local version = ZOI.VERSION or "1.8.9"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the 1.8.9 tag; the hash matches Fedora's sources
-- file (sha512). Upstream signs nothing.
local sha512 =
	"7054e5a0ad16c50c35f979a348b237a55d09121300884d9fff5eade5935ae9aa343db32606e993f72e752e8a1eafe87aa3b99ea9bf8d5b9b35f3f45432e6c0d1"

-- The official C implementation of BLAKE3, which AppStream's compose
-- library (@main/appstream) hashes with, built with CMake as Fedora and
-- Arch Linux (libblake3) build it, with the SIMD code CMake selects for
-- the target (SSE2 to AVX-512 assembly on x86-64, NEON on arm64), and
-- oneTBB (@main/onetbb) for blake3_hasher_update_tbb(), the multithreaded
-- hashing of large inputs, as Arch Linux. Upstream's test vectors run in test(), as
-- Fedora's %check runs them. Split into main (the library) and dev
-- (header, .so link, pkg-config file and CMake package).

metadata({
	name = "libblake3",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Official C implementation of the BLAKE3 cryptographic hash function",
	website = "https://github.com/BLAKE3-team/BLAKE3",
	git = "https://github.com/BLAKE3-team/BLAKE3",
	license = "Apache-2.0 OR CC0-1.0 OR Apache-2.0 WITH LLVM-exception",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jack O'Connor, Samuel Neves and the BLAKE3 contributors",
		website = "https://github.com/BLAKE3-team/BLAKE3",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libblake3.so" },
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
			libs = { "libblake3.so.0" },
			hints = { dnf = "blake3", pacman = "libblake3", apt = "libblake3-0" },
		},
	},
	tags = { "c", "library", "hash", "cryptography" },
	sources = {
		{
			url = "https://github.com/BLAKE3-team/BLAKE3/archive/" .. version .. "/blake3-" .. version .. ".tar.gz",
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
					"zoi:@core/make",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/onetbb:dev",
					-- The test vectors' driver.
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
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/onetbb",
				},
			},
			dev = {
				required = {
					"zoi:@main/libblake3",
					-- the CMake package finds TBB
					"zoi:@main/onetbb:dev",
				},
			},
		},
	},
})

local src = "BLAKE3-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libblake3.so",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
}

function build()
	once.run("built", function()
		cmake.configure(src .. "/c", "build", { "-DBUILD_SHARED_LIBS=ON", "-DBLAKE3_USE_TBB=ON" })
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE_A2")
	zlicense(src .. "/LICENSE_A2LLVM")
	zlicense(src .. "/LICENSE_CC0")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's test vectors against every SIMD implementation the
		-- architecture has (as Fedora's %check), then the staged library.
		main = [[
			case "$(uname -m)" in
				x86_64) flags="" ;;
				aarch64) flags="BLAKE3_NO_SSE2=1 BLAKE3_NO_SSE41=1 BLAKE3_NO_AVX2=1 BLAKE3_NO_AVX512=1 BLAKE3_USE_NEON=1" ;;
				*) flags="BLAKE3_NO_SSE2=1 BLAKE3_NO_SSE41=1 BLAKE3_NO_AVX2=1 BLAKE3_NO_AVX512=1" ;;
			esac
			make -C "$SRC/c" -f Makefile.testing $flags test
			readelf -d "$ROOT/usr/lib/libblake3.so.0" | grep -q 'SONAME.*libblake3.so.0'
			readelf -d "$ROOT/usr/lib/libblake3.so.0" | grep -q 'libtbb'
			nm -D "$ROOT/usr/lib/libblake3.so.0" | grep -q ' blake3_hasher_update_tbb'
		]],
		dev = [[
			test -f "$ROOT/usr/include/blake3.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libblake3)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
