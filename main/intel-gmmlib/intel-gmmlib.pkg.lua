local version = ZOI.VERSION or "22.10.2"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the intel-gmmlib-22.10.2 tag, pinned by hash; it
-- matches Alpine Linux's APKBUILD (sha512; Arch Linux pins it by sha256).
-- Upstream publishes no signature.
local sha512 =
	"577bb4b8ebe8d6e6dcf17b51bade741c0d523b462dfc188384e06d97f74419a27d3480c21f11f605801cb8b14c2d0d20c9d88e71e7da9af48a95590022081da5"

-- As Arch Linux: Intel's graphics memory management library, for
-- @main/intel-media-driver, with upstream's unit tests run as part of the
-- build (RUN_TEST_SUITE). Intel GPUs exist on x86 only: this package is
-- for amd64 and stays so.

metadata({
	name = "intel-gmmlib",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Intel Graphics Memory Management Library",
	website = "https://github.com/intel/gmmlib",
	git = "https://github.com/intel/gmmlib",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Intel Corporation",
		website = "https://github.com/intel/gmmlib",
	},
	provides = { "libigdgmm.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libigdgmm.so.12" },
		hints = { dnf = "intel-gmmlib", pacman = "intel-gmmlib", apt = "libigdgmm12" },
	},
	tags = { "c++", "library", "intel", "gpu", "graphics" },
	sources = {
		{
			url = "https://github.com/intel/gmmlib/archive/intel-gmmlib-" .. version .. ".tar.gz",
			name = "intel-gmmlib-" .. version .. ".tar.gz",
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
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
		},
	},
})

local src = "gmmlib-intel-gmmlib-" .. version

function build()
	cmake.configure(src, "build", {
		"-DCMAKE_BUILD_TYPE=Release",
		"-DRUN_TEST_SUITE=ON",
		"-Wno-dev",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE.md")
end

function test()
	-- The unit tests ran with the build; the staged library and its
	-- pkg-config file.
	sh.run([[
		test -e "$ROOT/usr/lib/libigdgmm.so.12"
		readelf -d "$ROOT/usr/lib/libigdgmm.so.12" >/dev/null
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" igdgmm
	]])
	return true
end
