local version = ZOI.VERSION or "0.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Arch Linux's
-- PKGBUILD and Gentoo's Manifest (SHA512). Upstream signs nothing.
local sha512 =
	"b8b632b8e0f2a3234ef61813212c237f648cd741e816ca57bd86f82f6459f7d755e2b70361d2aa43847874fb546a31a792ab1c3ba90292818ae7313438dc62d0"

-- Range-v3, the C++ ranges library std::ranges grew from, as Arch Linux
-- builds it: header-only, the tests, header checks, examples and
-- benchmarks off, the CMake package installed, and the Clang module map
-- renamed to range-v3.modulemap (as Arch Linux, so it does not claim
-- /usr/include/module.modulemap). CryFS (@main/cryfs) builds with it.
-- test() compiles a program against the staged headers.

metadata({
	name = "range-v3",
	repo = "main",
	version = version,
	revision = "1",
	description = "Experimental range library for C++11/14/17",
	website = "https://github.com/ericniebler/range-v3",
	git = "https://github.com/ericniebler/range-v3",
	license = "BSL-1.0 AND MIT AND NCSA",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Eric Niebler and the range-v3 contributors",
		website = "https://github.com/ericniebler/range-v3",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "range-v3-devel", pacman = "range-v3", apt = "librange-v3-dev" },
	},
	tags = { "c++", "library", "header-only", "ranges" },
	sources = {
		{
			url = "https://github.com/ericniebler/range-v3/archive/" .. version .. ".tar.gz",
			name = "range-v3-" .. version .. ".tar.gz",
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

local src = "range-v3-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DRANGE_V3_TESTS=OFF",
			"-DRANGE_V3_HEADER_CHECKS=OFF",
			"-DRANGE_V3_EXAMPLES=OFF",
			"-DRANGE_V3_PERF=OFF",
		})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	sh.run([[mv "$ROOT/usr/include/module.modulemap" "$ROOT/usr/include/range-v3.modulemap"]])
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- A program built with the staged headers filters, transforms and
	-- sums a range; the CMake package names the version.
	sh.run(
		[=[
		test -f "$ROOT/usr/include/range/v3/all.hpp"
		test -f "$ROOT/usr/include/range-v3.modulemap"
		test ! -e "$ROOT/usr/include/module.modulemap"
		grep -rqF "$VER" "$ROOT"/usr/lib/cmake/range-v3/range-v3-config-version.cmake
		cat > range-test.cpp <<'CPP'
#include <range/v3/all.hpp>
#include <vector>
int main()
{
	std::vector<int> v{1, 2, 3, 4, 5, 6};
	auto even_squares = v | ranges::views::filter([](int i) { return i % 2 == 0; })
		| ranges::views::transform([](int i) { return i * i; });
	return ranges::accumulate(even_squares, 0) == 56 ? 0 : 1;
}
CPP
		g++ -std=c++17 -I"$ROOT/usr/include" range-test.cpp -o range-test
		./range-test
	]=],
		{ VER = version }
	)
	return true
end
