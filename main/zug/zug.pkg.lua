local version = ZOI.VERSION or "0.1.2"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Fedora downloads it (a bundled
-- source of its krita package); the hash matches Fedora's sources file
-- (SHA512). Arch Linux builds the same tag from git. Upstream signs
-- nothing.
local sha512 =
	"ffe55f2c0f026da4c5384f4f2cc7fbd661f38d7dfc3ad50cccf8010f78df9c6a81a9bf4b157c5d85104dc9fcc13fb51fb2c93a86a7a6a7e0ae87d1f14b0d3155"

-- zug, transducers for C++, as Arch Linux builds it: header-only, with its
-- CMake package, and Arch Linux's cherry-pick of upstream commit c8c74ad
-- (patches/, the missing <algorithm> include in eager.hpp). Krita
-- (@main/kde/krita) uses it through lager (@main/lager). The tests,
-- examples and documentation are off (Arch Linux installs none of them;
-- its check() needs two more Catch2 3 cherry-picks); test() compiles a
-- program against the staged headers.

metadata({
	name = "zug",
	repo = "main",
	version = version,
	revision = "1",
	description = "Transducers for C++",
	website = "https://sinusoid.es/zug/",
	git = "https://github.com/arximboldi/zug",
	license = "BSL-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Juan Pedro Bolívar Puente",
		website = "https://sinusoid.es",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { pacman = "zug", apt = "libzug-dev" },
	},
	tags = { "c++", "library", "header-only", "functional" },
	sources = {
		{
			url = "https://github.com/arximboldi/zug/archive/v" .. version .. "/zug-" .. version .. ".tar.gz",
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
					"zoi:@core/patch",
				},
			},
		},
	},
})

local src = "zug-" .. version

function build()
	once.run("built", function()
		sh.run(
			[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/eager-include-algorithm.patch"]],
			{ SRC = src }
		)
		cmake.configure(src, "build", {
			"-Dzug_BUILD_TESTS=OFF",
			"-Dzug_BUILD_EXAMPLES=OFF",
			"-Dzug_BUILD_DOCS=OFF",
		})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- A program built with the staged headers filters and maps a vector
	-- through composed transducers.
	sh.run([=[
		test -f "$ROOT/usr/include/zug/transducer/eager.hpp"
		grep -q '<algorithm>' "$ROOT/usr/include/zug/transducer/eager.hpp"
		test -f "$ROOT/usr/lib/cmake/Zug/ZugConfig.cmake"
		cat > zug-test.cpp <<'CPP'
#include <zug/compose.hpp>
#include <zug/into_vector.hpp>
#include <zug/transducer/filter.hpp>
#include <zug/transducer/map.hpp>
int main()
{
	auto xf = zug::comp(zug::filter([](int x) { return x % 2 == 0; }),
		zug::map([](int x) { return x * 10; }));
	auto v = zug::into_vector(xf, std::vector<int>{1, 2, 3, 4});
	return (v.size() == 2 && v[0] == 20 && v[1] == 40) ? 0 : 1;
}
CPP
		g++ -std=c++17 -I"$ROOT/usr/include" zug-test.cpp -o zug-test
		./zug-test
	]=])
	return true
end
