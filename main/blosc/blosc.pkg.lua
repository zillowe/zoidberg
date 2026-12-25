local version = ZOI.VERSION or "1.21.7"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash is the one in Gentoo's
-- Manifest. Upstream signs nothing.
local sha512 =
	"ff8eedac003c8a972dad59e0cf787c3c329ff031b02e94d63ae99a0228ea4a50a6e6b80492916b66f6bd42aea5ed9cf4bec87b47df83a01cf98f4c68ff3b28c5"

-- Blosc 1, a compressor for blocks of numbers, as Arch Linux builds it:
-- with the system's LZ4, Snappy, zlib and Zstandard, without the static
-- library. OpenVDB (@main/openvdb) uses it.
--   main: the library
--   dev:  the headers, the .so link and the pkg-config file

metadata({
	name = "blosc",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Blocking, shuffling and lossless compression library",
	website = "https://www.blosc.org/",
	git = "https://github.com/Blosc/c-blosc",
	license = "BSD-3-Clause AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Blosc Development Team",
		website = "https://www.blosc.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libblosc.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
				libs = { "libblosc.so.1" },
				hints = { dnf = "blosc", pacman = "blosc", apt = "libblosc1" },
		},
	},
	tags = { "c", "library", "compression" },
	sources = {
		{
			url = "https://github.com/Blosc/c-blosc/archive/v" .. version .. "/c-blosc-" .. version .. ".tar.gz",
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
					"zoi:@core/gzip",
					"zoi:@core/lz4",
					"zoi:@core/ninja",
					"zoi:@core/snappy:dev",
					"zoi:@core/tar",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/pkgconf",
			"zoi:@core/python",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/lz4",
					"zoi:@core/snappy",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
			dev = {
				required = {
					"zoi:@main/blosc",
				},
			},
		},
	},
})

local src = "c-blosc-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libblosc.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_BENCHMARKS=OFF",
			"-DBUILD_FUZZERS=OFF",
			"-DBUILD_STATIC=OFF",
			"-DBUILD_TESTS=OFF",
			"-DDEACTIVATE_SNAPPY=OFF",
			"-DPREFER_EXTERNAL_LZ4=ON",
			"-DPREFER_EXTERNAL_ZLIB=ON",
			"-DPREFER_EXTERNAL_ZSTD=ON",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE.txt")
	zlicense(src .. "/LICENSES/BITSHUFFLE.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library knows every compressor, and gives back what it
		-- compressed.
		main = [[
			python3 -I - "$ROOT/usr/lib/libblosc.so.1" <<'PY'
import ctypes, sys
lib = ctypes.CDLL(sys.argv[1])
lib.blosc_list_compressors.restype = ctypes.c_char_p
names = lib.blosc_list_compressors().decode().split(",")
assert {"blosclz", "lz4", "lz4hc", "snappy", "zlib", "zstd"} <= set(names), names
size = ctypes.c_size_t
data = bytes(range(256)) * 64
packed = ctypes.create_string_buffer(len(data) + 16)
back = ctypes.create_string_buffer(len(data))
n = lib.blosc_compress_ctx(5, 1, size(4), size(len(data)), data, packed, size(len(packed)), b"zstd", size(0), 1)
assert 0 < n < len(data), n
assert lib.blosc_decompress_ctx(packed, back, size(len(data)), 1) == len(data)
assert back.raw == data
PY
			readelf -d "$ROOT/usr/lib/libblosc.so.1" | grep -q 'SONAME.*libblosc\.so\.1'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/blosc.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion blosc)" = "$VER"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
