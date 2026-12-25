local version = ZOI.VERSION or "0.9.1"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Fedora downloads it (a bundled
-- source of its krita package); the hash matches Fedora's sources file
-- (SHA512). Arch Linux builds the same tag from git. Upstream signs
-- nothing.
local sha512 =
	"b001a23b503610ce989f68fee8136723b3b2cc788558a37a373aaa0347acf615a647b44759cda7f5ab4a6f9f15f46dcb9f22eac569310201d95161e8892e3619"

-- immer, persistent and immutable data structures for C++, as Arch Linux
-- builds it: header-only, with its CMake package. Krita
-- (@main/kde/krita) uses it through lager (@main/lager). The tests,
-- examples, documentation and the Python/Guile extras are off (Arch Linux
-- installs none of them; its check() builds the tests, which need Boehm GC,
-- not packaged); test() compiles a program against the staged headers.

metadata({
	name = "immer",
	repo = "main",
	version = version,
	revision = "1",
	description = "Postmodern immutable and persistent data structures for C++",
	website = "https://sinusoid.es/immer",
	git = "https://github.com/arximboldi/immer",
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
		hints = { pacman = "immer", apt = "libimmer-dev" },
	},
	tags = { "c++", "library", "header-only", "data-structures" },
	sources = {
		{
			url = "https://github.com/arximboldi/immer/archive/v" .. version .. "/immer-" .. version .. ".tar.gz",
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

local src = "immer-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-Dimmer_BUILD_TESTS=OFF",
			"-Dimmer_BUILD_EXAMPLES=OFF",
			"-Dimmer_BUILD_DOCS=OFF",
			"-Dimmer_BUILD_EXTRAS=OFF",
		})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- A program built with the staged headers keeps two versions of a
	-- persistent vector. The CMake package says 0.9.0: upstream did not
	-- raise it for 0.9.1.
	sh.run(
		[=[
		test -f "$ROOT/usr/include/immer/flex_vector.hpp"
		grep -qF '"0.9.0"' "$ROOT/usr/lib/cmake/Immer/ImmerConfigVersion.cmake"
		cat > immer-test.cpp <<'CPP'
#include <immer/vector.hpp>
int main()
{
	const auto v0 = immer::vector<int>{};
	const auto v1 = v0.push_back(13);
	const auto v2 = v1.set(0, 42);
	return (v0.size() == 0 && v1[0] == 13 && v2[0] == 42) ? 0 : 1;
}
CPP
		g++ -std=c++17 -I"$ROOT/usr/include" immer-test.cpp -o immer-test
		./immer-test
	]=]
	)
	return true
end
