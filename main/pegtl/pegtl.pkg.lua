local version = ZOI.VERSION or "3.2.8"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Arch Linux builds the signed git commit of 3.2.9, for
-- which no tarball hash is published; 3.2.8 is the newest release with a
-- published hash.
local sha512 =
	"aecf9396edbdd65549603484d1841cd676b197d164ee2979ee5acaf657da4fa9ebc1a59fc8550cfa440ce27794cdc59cdf86a6521e4bda084c0600cb2c92f5cf"

-- The Parsing Expression Grammar Template Library, version 3 (a C++17
-- header-only parser library), as Arch Linux's pegtl3: the headers and the
-- CMake package files. usbguard parses its rule language with it.
-- Upstream's tests run in test() as Arch Linux runs them (the examples are
-- not built).

metadata({
	name = "pegtl",
	repo = "main",
	version = version,
	revision = "1",
	description = "Parsing Expression Grammar Template Library (v3)",
	website = "https://github.com/taocpp/PEGTL",
	git = "https://github.com/taocpp/PEGTL",
	license = "BSL-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dr. Colin Hirsch and Daniel Frey",
		website = "https://github.com/taocpp",
	},
	bins = {},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "PEGTL-devel", pacman = "pegtl3", apt = "tao-pegtl-dev" },
	},
	tags = { "c++", "library", "header-only", "parser" },
	sources = {
		{
			url = "https://github.com/taocpp/PEGTL/archive/" .. version .. "/PEGTL-" .. version .. ".tar.gz",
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

local src = "PEGTL-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DPEGTL_INSTALL_DOC_DIR=share/doc/pegtl",
			"-DPEGTL_INSTALL_CMAKE_DIR=lib/cmake/pegtl",
			"-DPEGTL_BUILD_EXAMPLES=OFF",
			"-DPEGTL_BUILD_TESTS=ON",
		})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests, then a grammar compiled against the staged
	-- headers.
	cmake.test("build")
	sh.run([[
		test -f "$ROOT/usr/include/tao/pegtl.hpp"
		test -f "$ROOT/usr/lib/cmake/pegtl/pegtl-config.cmake"
		w="$(mktemp -d "$PWD/pegtl-test.XXXXXX")"
		cat > "$w/t.cpp" <<'EOF'
#include <tao/pegtl.hpp>
namespace pegtl = tao::pegtl;
struct grammar : pegtl::seq< pegtl::plus< pegtl::digit >, pegtl::eof > {};
int main()
{
	pegtl::memory_input in( "1234", "t" );
	return pegtl::parse< grammar >( in ) ? 0 : 1;
}
EOF
		c++ -std=c++17 -I"$ROOT/usr/include" "$w/t.cpp" -o "$w/t"
		"$w/t"
		rm -rf "$w"
	]])
	return true
end
