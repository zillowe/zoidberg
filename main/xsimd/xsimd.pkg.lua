local version = ZOI.VERSION or "14.3.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Fedora downloads it; the hash
-- matches Fedora's sources file (SHA512). Arch Linux builds the same tag
-- from git. Upstream signs nothing.
local sha512 =
	"a8ba9b60eb12fcd8af63af2ec0184cb44c4fd92774fd16ad370505c6b793727d4da917b72ee993174adb51f5fa6c0b0aee74bfb8b16db37ae201e916b9a6c91d"

-- xsimd, C++ wrappers for SIMD intrinsics (SSE, AVX, NEON, SVE, ...), as
-- Arch Linux builds it: header-only, with its CMake package and pkg-config
-- file. Krita (@main/kde/krita) builds its pixel compositing with it.
-- Upstream's tests (doctest, not packaged) are off, as Arch Linux builds
-- none; test() compiles a vectorised program against the staged headers.

metadata({
	name = "xsimd",
	repo = "main",
	version = version,
	revision = "1",
	description = "C++ wrappers for SIMD intrinsics and parallelized, optimized mathematical functions",
	website = "https://github.com/xtensor-stack/xsimd",
	git = "https://github.com/xtensor-stack/xsimd",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "QuantStack and the xsimd contributors",
		website = "https://github.com/xtensor-stack/xsimd",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "xsimd-devel", pacman = "xsimd", apt = "libxsimd-dev" },
	},
	tags = { "c++", "library", "header-only", "simd" },
	sources = {
		{
			url = "https://github.com/xtensor-stack/xsimd/archive/" .. version .. "/xsimd-" .. version .. ".tar.gz",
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
				},
			},
		},
	},
})

local src = "xsimd-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DBUILD_TESTS=OFF" })
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- A program built with the staged headers adds two batches with the
	-- default architecture; the pkg-config file names the version.
	sh.run(
		[=[
		test -f "$ROOT/usr/include/xsimd/xsimd.hpp"
		test -f "$ROOT/usr/share/cmake/xsimd/xsimdConfig.cmake"
		test "$(pkg-config --with-path="$ROOT/usr/share/pkgconfig" --modversion xsimd)" = "$VER"
		cat > xsimd-test.cpp <<'CPP'
#include <xsimd/xsimd.hpp>
int main()
{
	using batch = xsimd::batch<float>;
	batch a(1.5f), b(2.5f);
	auto c = a + b;
	for (std::size_t i = 0; i < batch::size; ++i)
		if (c.get(i) != 4.0f)
			return 1;
	return 0;
}
CPP
		g++ -std=c++17 -I"$ROOT/usr/include" xsimd-test.cpp -o xsimd-test
		./xsimd-test
	]=],
		{ VER = version }
	)
	return true
end
