local version = ZOI.VERSION or "2.5.3"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the v2.5.3 tag (upstream signs nothing and publishes
-- no tarball of its own), pinned by the sha512 of Gentoo's Manifest; its
-- BLAKE2b there matches Arch Linux's PKGBUILD.
local sha512 =
	"d7222ae62cf2ac0f858567af0e539bd34cef47827004f805261007943e8e02370fcf16cbf0302581766353bf28317dd280a885fdc775baaa3e519aa2cf2f2eca"

-- doctest, the single-header C++ testing framework, which ccache
-- (@main/ccache) builds its unit tests with. Built as Arch Linux builds
-- it, with CMake (the header and its CMake package); upstream's own tests
-- run in test(), as Arch's check().

metadata({
	name = "doctest",
	repo = "main",
	version = version,
	revision = "1",
	description = "The lightest feature-rich C++ single-header testing framework",
	website = "https://github.com/doctest/doctest",
	git = "https://github.com/doctest/doctest",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Viktor Kirilov and the doctest contributors",
		website = "https://github.com/doctest/doctest",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		hints = { dnf = "doctest-devel", pacman = "doctest", apt = "doctest-dev" },
	},
	tags = { "cpp", "library", "testing", "header-only" },
	sources = {
		{
			url = "https://github.com/doctest/doctest/archive/v" .. version .. "/doctest-" .. version .. ".tar.gz",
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

local src = "doctest-" .. version

function build()
	cmake.configure(src, "build", { "-Wno-dev" })
	cmake.build("build")
end

function package()
	cmake.install("build")
	zdoc(src .. "/README.md")
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- Upstream's tests (Arch Linux's check()), then a test program built
	-- with the staged header runs one passing case, and finds a failing one.
	cmake.test("build")
	sh.run(
		[=[
		test -f "$ROOT/usr/include/doctest/doctest.h"
		test -f "$ROOT/usr/lib/cmake/doctest/doctestConfig.cmake"
		grep -qF "$VER" "$ROOT/usr/lib/cmake/doctest/doctestConfigVersion.cmake"
		w="$(mktemp -d "$PWD/doctest-test.XXXXXX")"
		cat > "$w/t.cpp" <<'CPP'
#define DOCTEST_CONFIG_IMPLEMENT_WITH_MAIN
#include <doctest/doctest.h>

static int twice(int x) { return 2 * x; }

TEST_CASE("twice") {
	CHECK(twice(21) == 42);
}

TEST_CASE("broken" * doctest::skip(true)) {
	CHECK(twice(1) == 3);
}
CPP
		g++ -std=c++11 -I"$ROOT/usr/include" "$w/t.cpp" -o "$w/t"
		"$w/t" > "$w/out"
		grep -q 'Status: SUCCESS' "$w/out"
		if "$w/t" --no-skip >/dev/null; then
			echo "doctest passed a failing check" >&2
			exit 1
		fi
		rm -rf "$w"
	]=],
		{ VER = version }
	)
	return true
end
