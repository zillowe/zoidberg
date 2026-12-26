local version = ZOI.VERSION or "2.1.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Fedora's sources
-- file (SHA512). Upstream signs nothing.
local sha512 =
	"373928a769bce519aa321b92a855838e663d4ccf123de0e9f66ac7ced28fda2aeb299085532f7d4867a630c06ed2a5c6ee32aadb692887d496e156c0c0b1f83d"

-- The parallel hashmap, header-only hash maps and B-trees for C++, as
-- Fedora packages it: only the headers (upstream installs no CMake package).
-- The tests and examples are off; test() compiles a program against the
-- staged headers. DwarFS (@main/dwarfs) builds with it.

metadata({
	name = "parallel-hashmap",
	repo = "main",
	version = version,
	revision = "1",
	description = "Family of header-only, fast and memory-friendly hashmap and btree containers",
	website = "https://greg7mdp.github.io/parallel-hashmap/",
	git = "https://github.com/greg7mdp/parallel-hashmap",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Gregory Popovitch and the parallel-hashmap contributors",
		website = "https://github.com/greg7mdp/parallel-hashmap",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		files = { "/usr/include/parallel_hashmap/phmap.h" },
		hints = { dnf = "parallel-hashmap-devel" },
	},
	tags = { "c++", "library", "header-only", "hashmap" },
	sources = {
		{
			url = "https://github.com/greg7mdp/parallel-hashmap/archive/v" .. version .. "/parallel-hashmap-" .. version .. ".tar.gz",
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

local src = "parallel-hashmap-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DPHMAP_BUILD_EXAMPLES=OFF",
			"-DPHMAP_BUILD_TESTS=OFF",
			"-DPHMAP_INSTALL=ON",
		})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- A program built with the staged headers fills a hash map and a B-tree;
	-- the headers name the version.
	sh.run(
		[=[
		t="$(mktemp -d "$PWD/phmap-test.XXXXXX")"
		cat > "$t/t.cpp" <<'CPP'
#include <iostream>
#include <parallel_hashmap/btree.h>
#include <parallel_hashmap/phmap.h>
#include <parallel_hashmap/phmap_config.h>
int main()
{
	phmap::parallel_flat_hash_map<int, int> squares;
	phmap::btree_set<int> sorted;
	for (int i = 1000; i > 0; --i) {
		squares[i] = i * i;
		sorted.insert(i);
	}
	if (squares.size() != 1000 || squares.at(12) != 144 || *sorted.begin() != 1)
		return 1;
	std::cout << PHMAP_VERSION_MAJOR << '.' << PHMAP_VERSION_MINOR << '.' << PHMAP_VERSION_PATCH << '\n';
}
CPP
		g++ -std=c++17 -I"$ROOT/usr/include" "$t/t.cpp" -o "$t/t"
		test "$("$t/t")" = "$VER"
		rm -r "$t"
	]=],
		{ VER = version }
	)
	return true
end
