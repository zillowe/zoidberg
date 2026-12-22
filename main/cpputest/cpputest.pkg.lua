local version = ZOI.VERSION or "4.0"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Arch Linux's sha512sums.
-- Upstream signs nothing.
local sha512 =
	"5f7d6f9e34a462b35a0161a7486fd56074f5b07f92d029a3c57741c72df7bbc6ea4f98b1e57e9c500ad6d57c303d222afe523d59ec943f4461f67ce5be74dd77"

-- CppUTest, the C/C++ unit testing and mocking framework, as Arch Linux
-- builds it: static libraries only (CppUTest and CppUTestExt), long long
-- and C++11 support, CMake's policy floor for its old minimum version,
-- with upstream's tests. main/roc-toolkit's test suite uses it.

metadata({
	name = "cpputest",
	repo = "main",
	version = version,
	revision = "1",
	description = "Unit testing and mocking framework for C/C++",
	website = "https://cpputest.github.io/",
	git = "https://github.com/cpputest/cpputest",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The CppUTest contributors",
		website = "https://cpputest.github.io/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/include/CppUTest/TestHarness.h" },
		hints = { dnf = "cpputest-devel", pacman = "cpputest", apt = "cpputest" },
	},
	tags = { "c++", "library", "testing", "development" },
	sources = {
		{
			url = "https://github.com/cpputest/cpputest/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "cpputest-" .. version .. ".tar.gz",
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
	runtime = {
		required = {
			"zoi:@core/gcc",
		},
	},
})

local src = "cpputest-" .. version

function build()
	cmake.configure(src, "build", {
		"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
		"-DLONGLONG=ON",
		"-DC++11=ON",
		"-Wno-dev",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then a test linked
	-- against the staged libraries passes.
	cmake.test("build")
	sh.run([[
		test -f "$ROOT/usr/lib/libCppUTest.a"
		test -f "$ROOT/usr/lib/libCppUTestExt.a"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" cpputest
		cat > t.cpp <<'EOF2'
#include <CppUTest/CommandLineTestRunner.h>
#include <CppUTest/TestHarness.h>
TEST_GROUP(Zoi) {};
TEST(Zoi, Adds) { LONGS_EQUAL(4, 2 + 2); }
int main(int argc, char **argv) { return CommandLineTestRunner::RunAllTests(argc, argv); }
EOF2
		c++ t.cpp -o t -I"$ROOT/usr/include" "$ROOT/usr/lib/libCppUTest.a"
		./t
		rm t.cpp t
	]])
	return true
end
