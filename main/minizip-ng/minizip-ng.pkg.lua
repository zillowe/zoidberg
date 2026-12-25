local version = ZOI.VERSION or "4.2.2"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Gentoo downloads it; the hash
-- matches Gentoo's Manifest (SHA512). Arch Linux builds the same tag from
-- git. Upstream signs nothing.
local sha512 =
	"247e8e6a022dccfb19e1e2239e024adebbef4cba88c433997d41f3dd0cb9b09003fdcc0a77675ae1885b2ad7ec34c7fe222f7fc4ffda08b2ecf5de3f5d7d8262"

-- minizip-ng, the zip manipulation library (a fork of zlib's minizip), as
-- Arch Linux builds it: shared, named libminizip-ng with its headers in
-- /usr/include/minizip-ng (so it sits beside zlib's own minizip,
-- @core/zlib's minizip), with deflate (zlib: Arch Linux links zlib-ng,
-- which is not packaged; @core/zlib is the reference zlib), bzip2, LZMA,
-- Zstandard, PPMd, PKWARE and WinZip AES encryption through OpenSSL, and
-- the minizip 1.x compatibility API. libbsd is off, as in Arch Linux's
-- build (not among its dependencies). OpenColorIO (@main/opencolorio)
-- reads OCIO archives with it. Upstream's tests (the CLI round trips and
-- the GoogleTest unit tests, with @core/gtest, as Gentoo) run in test().
--   main: libminizip-ng
--   dev:  the headers, .so link, libppmd.a, pkg-config file and CMake package

metadata({
	name = "minizip-ng",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Fork of the popular zip manipulation library found in the zlib distribution",
	website = "https://github.com/zlib-ng/minizip-ng",
	git = "https://github.com/zlib-ng/minizip-ng",
	license = "Zlib",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Nathan Moinvaziri and the minizip-ng contributors",
		website = "https://github.com/zlib-ng/minizip-ng",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libminizip-ng.so" },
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
			libs = { "libminizip-ng.so.1" },
			hints = { dnf = "minizip-ng", pacman = "minizip-ng" },
		},
	},
	tags = { "c", "library", "zip", "compression" },
	sources = {
		{
			url = "https://github.com/zlib-ng/minizip-ng/archive/refs/tags/" .. version .. ".tar.gz",
			name = "minizip-ng-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/gtest:dev",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/glibc",
					"zoi:@core/openssl",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
			dev = {
				required = {
					"zoi:@main/minizip-ng",
				},
			},
		},
	},
})

local src = "minizip-ng-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libminizip-ng.so",
	"usr/lib/libppmd.a",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_SHARED_LIBS=ON",
			"-DMZ_LIB_SUFFIX=-ng",
			"-DMZ_COMPAT=ON",
			"-DMZ_FETCH_LIBS=OFF",
			"-DMZ_FORCE_FETCH_LIBS=OFF",
			"-DMZ_ZLIB=ON",
			"-DMZ_BZIP2=ON",
			"-DMZ_LZMA=ON",
			"-DMZ_ZSTD=ON",
			"-DMZ_PPMD=ON",
			"-DMZ_PKCRYPT=ON",
			"-DMZ_WZAES=ON",
			"-DMZ_OPENSSL=ON",
			"-DMZ_LIBBSD=OFF",
			"-DMZ_BUILD_TESTS=ON",
			"-DMZ_BUILD_UNIT_TESTS=ON",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	-- The test programs are not part of the package.
	sh.run([[rm -rf "$ROOT/usr/bin"]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end
	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- One at a time: the tests of a method work on the same archive (zip,
		-- list, append, erase) without declaring that order.
		main = [[
			ctest --test-dir build --output-on-failure --timeout 300 -j1 </dev/null
			test -e "$ROOT/usr/lib/libminizip-ng.so.1"
			for lib in libz libbz2 liblzma libzstd libcrypto; do
				readelf -d "$ROOT/usr/lib/libminizip-ng.so.1" | grep -q "$lib"
			done
		]],
		dev = [[
			test -f "$ROOT/usr/include/minizip-ng/mz_zip.h"
			test -f "$ROOT/usr/include/minizip-ng/unzip.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion minizip-ng)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/minizip-ng/minizip-ng-config.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
