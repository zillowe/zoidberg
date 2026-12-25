local version = ZOI.VERSION or "1.4.1"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.4.1 tag; the hash matches Arch Linux's
-- PKGBUILD (sha512sums), Alpine Linux's APKBUILD and Fedora's sources
-- file. Upstream signs nothing.
local sha512 =
	"c77dba232537e71f930a9a54f4e7575debcac10bbfa67f002a3b7262889871d146de583b774b5c8a0b5bf5a7471ee17c375bda6bb4f3f3cf52e1d33313231be2"

-- Tessil's robin-map: header-only C++ hash map and hash set with robin
-- hood hashing (tsl::robin_map, tsl::robin_set), as Arch Linux packages
-- it: the headers and the tsl-robin-map CMake package. nanobind
-- (@main/python/nanobind) uses it instead of its bundled copy. Upstream's
-- tests need Boost.Test and are not built (Arch Linux builds none either);
-- test() builds a program through the staged CMake package.

metadata({
	name = "robin-map",
	repo = "main",
	version = version,
	revision = "1",
	description = "C++ implementation of a fast hash map and hash set using robin hood hashing",
	website = "https://github.com/Tessil/robin-map",
	git = "https://github.com/Tessil/robin-map",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Thibaut Goetghebuer-Planchon",
		website = "https://github.com/Tessil",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "robin-map-devel", pacman = "robin-map", apt = "robin-map-dev" },
	},
	tags = { "c++", "library", "header-only", "hash-map" },
	sources = {
		{
			url = "https://github.com/Tessil/robin-map/archive/v" .. version .. "/robin-map-" .. version .. ".tar.gz",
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

local src = "robin-map-" .. version

function build()
	cmake.configure(src, "build", {})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zdoc(src .. "/README.md")
	zlicense(src .. "/LICENSE")
end

function test()
	sh.run([=[
		test -f "$ROOT/usr/include/tsl/robin_map.h"
		t="$(mktemp -d)"
		cat > "$t/t.cpp" <<'CPP'
#include <tsl/robin_map.h>
#include <tsl/robin_set.h>
#include <string>
int main()
{
	tsl::robin_map<std::string, int> m;
	for (int i = 0; i < 1000; i++)
		m[std::to_string(i)] = i;
	m.erase("500");
	tsl::robin_set<int> s{ 1, 2, 3 };
	return (m.size() == 999 && m.at("999") == 999 && !m.count("500") && s.count(2)) ? 0 : 1;
}
CPP
		cat > "$t/CMakeLists.txt" <<'EOF'
cmake_minimum_required(VERSION 3.16)
project(zoiprobe LANGUAGES CXX)
find_package(tsl-robin-map CONFIG REQUIRED)
add_executable(t t.cpp)
target_link_libraries(t PRIVATE tsl::robin_map)
EOF
		cmake -S "$t" -B "$t/b" -G Ninja -DCMAKE_PREFIX_PATH="$ROOT/usr"
		cmake --build "$t/b"
		"$t/b/t"
		rm -r "$t"
	]=])
	return true
end
