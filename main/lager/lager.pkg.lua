local version = ZOI.VERSION or "0.1.3"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Arch Linux and Fedora download
-- it (Fedora as a bundled source of its krita package); the hash matches
-- Fedora's sources file (SHA512). Upstream signs nothing.
local sha512 =
	"ac942a55c2cdc5cb8846534f772e13d9395d8762298978a0edfa84c6282fa83fa5105160ad65fff5170e6861568228ce9d20d1b44617b006ca3c4e57e1964d54"

-- lager, value-oriented C++ state management (unidirectional data flow,
-- cursors and lenses), as Arch Linux builds it: header-only, with its
-- CMake package. Krita (@main/kde/krita) builds its brush engines' option
-- models with it. Its headers include immer and zug, so those come along.
-- The tests, failure tests, examples (with the web debugger's) and
-- documentation are off, as Arch Linux; test() compiles a program against
-- the staged headers.

metadata({
	name = "lager",
	repo = "main",
	version = version,
	revision = "1",
	description = "C++ library for value-oriented design using the unidirectional data-flow architecture",
	website = "https://sinusoid.es/lager",
	git = "https://github.com/arximboldi/lager",
	license = "MIT",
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
		hints = { pacman = "lager" },
	},
	tags = { "c++", "library", "header-only", "functional" },
	sources = {
		{
			url = "https://github.com/arximboldi/lager/archive/v" .. version .. "/lager-" .. version .. ".tar.gz",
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
					-- the headers include Boost's
					"zoi:@main/boost:dev",
					"zoi:@main/immer",
					"zoi:@main/zug",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@main/boost:dev",
			"zoi:@main/immer",
			"zoi:@main/zug",
		},
	},
})

local src = "lager-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-Dlager_BUILD_TESTS=OFF",
			"-Dlager_BUILD_FAILURE_TESTS=OFF",
			"-Dlager_BUILD_EXAMPLES=OFF",
			"-Dlager_BUILD_DEBUGGER_EXAMPLES=OFF",
			"-Dlager_BUILD_DOCS=OFF",
		})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- A program built with the staged headers (and the installed immer and
	-- zug) watches a state through a cursor and a lens.
	sh.run([=[
		test -f "$ROOT/usr/include/lager/store.hpp"
		test -f "$ROOT/usr/include/lager/resources_path.hpp"
		test -f "$ROOT/usr/lib/cmake/Lager/LagerConfig.cmake"
		cat > lager-test.cpp <<'CPP'
#include <lager/cursor.hpp>
#include <lager/lenses.hpp>
#include <lager/state.hpp>
struct point { int x = 0; int y = 0; };
int main()
{
	auto s = lager::make_state(point{1, 2}, lager::automatic_tag{});
	lager::cursor<int> y = s.zoom(lager::lenses::attr(&point::y));
	int seen = 0;
	y.watch([&](int v) { seen = v; });
	s.set(point{1, 7});
	return (y.get() == 7 && seen == 7) ? 0 : 1;
}
CPP
		g++ -std=c++17 -I"$ROOT/usr/include" lager-test.cpp -o lager-test
		./lager-test
	]=])
	return true
end
