local version = ZOI.VERSION or "1.27"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (SHA512) for GitHub's archive of the release
-- tag, at the URL Fedora downloads it from. Upstream publishes no tarball of
-- its own and does not sign releases. Arch Linux has 1.26, from git.
local sha512 =
	"df08d1224cb20bb75e7dc71e519ea9e5553ba78602e03cd372447b88cb41731a683f2fed71c849940025fcb3a1c123781047071417faa778116d1527834a40fa"

-- As Arch Linux builds it: the shared library (no static one), the
-- libdeflate-gzip and libdeflate-gunzip programs, and upstream's test
-- programs for check (built against zlib, which they compare with).

metadata({
	name = "libdeflate",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Heavily optimized library for DEFLATE/zlib/gzip compression and decompression",
	website = "https://github.com/ebiggers/libdeflate",
	git = "https://github.com/ebiggers/libdeflate",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Eric Biggers",
		website = "https://github.com/ebiggers",
	},
	bins = { "libdeflate-gzip", "libdeflate-gunzip" },
	provides = { "libdeflate.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libdeflate.so.0" },
		hints = { dnf = "libdeflate", pacman = "libdeflate" },
	},
	tags = { "c", "library", "compression", "deflate", "gzip" },
	sources = {
		{
			url = "https://github.com/ebiggers/libdeflate/archive/v" .. version .. "/libdeflate-" .. version .. ".tar.gz",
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
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					-- upstream's tests compare with zlib
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

local src = "libdeflate-" .. version

function build()
	cmake.configure(src, "build", {
		"-DLIBDEFLATE_BUILD_STATIC_LIB=OFF",
		"-DLIBDEFLATE_BUILD_TESTS=ON",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then a round trip through
	-- the staged programs, read back by gzip's format.
	sh.run(
		[[
		ctest --test-dir build --output-on-failure
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		w="$(mktemp -d "$PWD/libdeflate-test.XXXXXX")"
		seq 1 20000 > "$w/t"
		cp "$w/t" "$w/orig"
		"$ROOT/usr/bin/libdeflate-gzip" -9 "$w/t"
		"$ROOT/usr/bin/libdeflate-gunzip" "$w/t.gz"
		cmp "$w/t" "$w/orig"
		rm -rf "$w"
		test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libdeflate)" = "$VER"
	]],
		{ VER = version }
	)
	return true
end
