local version = ZOI.VERSION or "3.16.1"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the v3.16.1 tag; the hash matches Fedora's sources
-- file (sha512). Arch Linux builds the signed git tag instead; the archive
-- itself is not signed.
local sha512 =
	"a6b0f1d1bd9178382f06de9773b31e3efdcdfb20fc3b65b23d9675e0838da6f64c417a75e062bda918dd28781e5d11a78e7130cef2394e676c7bc2da9e49106b"

-- As Arch Linux builds it: Catch2 3 as static libraries (Catch2 and
-- Catch2Main), with the headers, the CMake package (Catch2::Catch2,
-- catch_discover_tests), the pkg-config files and the Meson/CTest
-- integration scripts; upstream's self-tests are built (a development
-- build, without -Werror) and run, without the approval tests, as Arch.
-- spdlog, nuspell and usbguard run their test suites with it.

metadata({
	name = "catch2",
	repo = "main",
	version = version,
	revision = "1",
	description = "Modern, C++-native test framework for unit tests, TDD and BDD",
	website = "https://github.com/catchorg/Catch2",
	git = "https://github.com/catchorg/Catch2",
	license = "BSL-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Martin Hořeňovský, Phil Nash and the Catch2 contributors",
		website = "https://github.com/catchorg/Catch2",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "catch-devel", pacman = "catch2", apt = "catch2" },
	},
	tags = { "c++", "library", "testing", "header" },
	sources = {
		{
			url = "https://github.com/catchorg/Catch2/archive/v" .. version .. "/Catch2-" .. version .. ".tar.gz",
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
					-- the self-tests' scripts
					"zoi:@core/python",
				},
			},
		},
	},
})

local src = "Catch2-" .. version

local probe = [==[
#include <catch2/catch_test_macros.hpp>
static int twice(int x) { return 2 * x; }
TEST_CASE("twice doubles") { REQUIRE(twice(21) == 42); }]==]

function build()
	cmake.configure(src, "build", {
		"-DCATCH_BUILD_EXAMPLES=OFF",
		"-DCATCH_ENABLE_COVERAGE=OFF",
		"-DCATCH_ENABLE_WERROR=OFF",
		"-DBUILD_TESTING=ON",
		"-DCATCH_DEVELOPMENT_BUILD=ON",
		"-DBUILD_SHARED_LIBS=OFF",
		"-Wno-dev",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- Upstream's self-tests without the approval tests (Arch Linux's
	-- check()); then a test linked with Catch2::Catch2WithMain through the
	-- staged CMake package.
	cmake.test("build", { "--exclude-regex", "ApprovalTests" })
	sh.run(
		[[
		t="$(mktemp -d)"
		printf '%s\n' "$PROBE" > "$t/t.cpp"
		cat > "$t/CMakeLists.txt" <<'EOF'
cmake_minimum_required(VERSION 3.16)
project(probe CXX)
find_package(Catch2 3 REQUIRED)
add_executable(probe t.cpp)
target_link_libraries(probe PRIVATE Catch2::Catch2WithMain)
EOF
		cmake -S "$t" -B "$t/b" -G Ninja -DCMAKE_PREFIX_PATH="$ROOT/usr"
		cmake --build "$t/b"
		"$t/b/probe" | grep -q 'All tests passed'
		test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --with-path="$ROOT/usr/share/pkgconfig" --modversion catch2)" = "$VER"
		rm -r "$t"
	]],
		{ PROBE = probe, VER = version }
	)
	return true
end
