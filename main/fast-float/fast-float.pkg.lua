local version = ZOI.VERSION or "9.0.1"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Fedora's sources file
-- (SHA512; Arch Linux builds the git tag). Upstream signs nothing.
local sha512 =
	"f13b2669fc3a5f73bb38a6948cbed6d89dc27dee151ed99f9bd3eb85a09c073e5fa21018a9f72f8235872343e66b0d9a5497d4e2517af7fda8b3f38a58e4f924"

-- fast_float, header-only exact from_chars() for float and double, as Arch
-- Linux's fast_float installs it: the headers and the CMake package
-- (FastFloat::fast_float). Upstream's tests need doctest (not packaged)
-- and fetch a supplemental data repository at configure time, so they stay
-- off; test() parses numbers with the staged headers. @main/gnome/vte
-- builds against it instead of its bundled copy.

metadata({
	name = "fast-float",
	repo = "main",
	version = version,
	revision = "1",
	description = "Fast and exact C++ from_chars for float and double",
	website = "https://github.com/fastfloat/fast_float",
	git = "https://github.com/fastfloat/fast_float",
	license = "Apache-2.0 OR BSL-1.0 OR MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Daniel Lemire and the fast_float contributors",
		website = "https://github.com/fastfloat/fast_float",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/include/fast_float/fast_float.h" },
		hints = { dnf = "fast_float-devel", pacman = "fast_float", apt = "libfast-float-dev" },
	},
	tags = { "c++", "library", "header", "parser" },
	sources = {
		{
			url = "https://github.com/fastfloat/fast_float/archive/v" .. version .. "/fast_float-" .. version .. ".tar.gz",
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

local src = "fast_float-" .. version

function build()
	cmake.configure(src, "build", {
		"-DFASTFLOAT_TEST=OFF",
		"-Wno-dev",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE-MIT")
	zlicense(src .. "/LICENSE-APACHE")
	zlicense(src .. "/LICENSE-BOOST")
end

function test()
	-- Exact parsing (round-to-even, exponents) with the staged headers,
	-- found through the staged CMake package.
	sh.run([[
		test -f "$ROOT/usr/include/fast_float/fast_float.h"
		t="$(mktemp -d)"
		cat > "$t/t.cpp" <<'EOF'
#include <fast_float/fast_float.h>
#include <cstring>
int main() {
	const char *s = "3.1415926535897932384626e-2 junk";
	double d = 0;
	auto r = fast_float::from_chars(s, s + std::strlen(s), d);
	if (r.ec != std::errc() || d != 0.031415926535897934 || std::strcmp(r.ptr, " junk") != 0)
		return 1;
	float f = 0;
	const char *h = "9007199254740993";
	fast_float::from_chars(h, h + std::strlen(h), f);
	return f == 9007199254740992.0f ? 0 : 2;
}
EOF
		cat > "$t/CMakeLists.txt" <<'EOF'
cmake_minimum_required(VERSION 3.16)
project(probe CXX)
find_package(FastFloat REQUIRED)
add_executable(probe t.cpp)
target_link_libraries(probe PRIVATE FastFloat::fast_float)
EOF
		cmake -S "$t" -B "$t/b" -G Ninja -DCMAKE_PREFIX_PATH="$ROOT/usr"
		cmake --build "$t/b"
		"$t/b/probe"
		rm -r "$t"
	]])
	return true
end
