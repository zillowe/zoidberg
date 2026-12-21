local version = ZOI.VERSION or "4.2.1"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Arch Linux's utf8cpp
-- PKGBUILD (sha256; the distributions that publish a sha512 carry 5.0.1,
-- whose CMake files need a patch). Upstream signs nothing.
local sha256 = "6d6a5493a111884cc085ee31babfe6d9960c8fb08fc80a64852eaeea8323dbc1"

-- UTF8-CPP, header-only UTF-8 handling for C++, as Arch Linux's utf8cpp
-- builds it: the headers (/usr/include/utf8cpp) and the CMake package
-- (utf8cpp::utf8cpp). Upstream's tests need its ftest submodule, which the
-- archive lacks (Arch Linux runs none); test() converts strings with the
-- staged headers. @main/taglib builds against it instead of its bundled
-- copy.

metadata({
	name = "utfcpp",
	repo = "main",
	version = version,
	revision = "1",
	description = "UTF-8 with C++ in a portable way",
	website = "https://github.com/nemtrif/utfcpp",
	git = "https://github.com/nemtrif/utfcpp",
	license = "BSL-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Nemanja Trifunovic",
		website = "https://github.com/nemtrif",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/include/utf8cpp/utf8.h" },
		hints = { dnf = "utf8cpp-devel", pacman = "utf8cpp", apt = "libutfcpp-dev" },
	},
	tags = { "c++", "library", "header", "unicode", "utf-8" },
	sources = {
		{
			url = "https://github.com/nemtrif/utfcpp/archive/v" .. version .. "/utfcpp-" .. version .. ".tar.gz",
			sha256 = sha256,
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

local src = "utfcpp-" .. version

function build()
	cmake.configure(src, "build", {
		"-DUTF8_TESTS=OFF",
		"-DUTF8_SAMPLES=OFF",
		"-Wno-dev",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Validation and UTF-8/UTF-16 conversion with the staged headers,
	-- found through the staged CMake package.
	sh.run([[
		test -f "$ROOT/usr/include/utf8cpp/utf8.h"
		t="$(mktemp -d)"
		cat > "$t/t.cpp" <<'EOF'
#include <utf8.h>
#include <string>
int main() {
	std::string s = "b\xc3\xbc" "cher";
	if (!utf8::is_valid(s.begin(), s.end()) || utf8::distance(s.begin(), s.end()) != 6)
		return 1;
	std::u16string w = utf8::utf8to16(s);
	return w.size() == 6 && w[1] == 0xfc && utf8::utf16to8(w) == s ? 0 : 2;
}
EOF
		cat > "$t/CMakeLists.txt" <<'EOF'
cmake_minimum_required(VERSION 3.16)
project(probe CXX)
find_package(utf8cpp REQUIRED)
add_executable(probe t.cpp)
target_link_libraries(probe PRIVATE utf8cpp::utf8cpp)
EOF
		cmake -S "$t" -B "$t/b" -G Ninja -DCMAKE_PREFIX_PATH="$ROOT/usr"
		cmake --build "$t/b"
		"$t/b/probe"
		rm -r "$t"
	]])
	return true
end
