local version = ZOI.VERSION or "1.58.0"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- Upstream publishes no release tarball and does not sign releases: this is
-- the GitHub archive of the dap-<version>-a tag Arch Linux builds.
local sha512 =
	"36f31cf7b90190820f5a5b7df679a3ca1a4f51b58a7a4c46f85c7b55b0ad9dbeba3436992b5eb8a3fd4499fc38bbf2b16f834f5f1989717f151abf13c262c747"

-- The googletest commit cppdap's tag pins as its submodule (GitHub's
-- archive of that commit, which the tag's archive leaves out), only to
-- build upstream's unit tests.
local googletest_commit = "0a03480824b4fc7883255dbd2fd8940c9f81e22e"
local googletest_sha512 =
	"55867a2e39647a7846506446d642dcd740711dee8c0dfe25887fd6ad361161617f3d462bdb415dfba20693849949c022e97e2de65dd731cc63b9466edd1c8b87"

-- As Arch Linux builds it: the shared library, with the system's
-- nlohmann-json and the two upstream commits Arch cherry-picks
-- (patches/). Arch runs no tests; upstream's unit tests run here. Rocky
-- Linux does not ship cppdap.

metadata({
	name = "cppdap",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "C++ library for the Debug Adapter Protocol",
	website = "https://github.com/google/cppdap",
	git = "https://github.com/google/cppdap",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Google LLC",
		website = "https://github.com/google/cppdap",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "cpp", "library", "debugger" },
	sources = {
		{
			url = "https://github.com/google/cppdap/archive/refs/tags/dap-" .. version .. "-a.tar.gz",
			name = "cppdap-dap-" .. version .. "-a.tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://github.com/google/googletest/archive/" .. googletest_commit .. ".tar.gz",
			name = "googletest-" .. googletest_commit .. ".tar.gz",
			sha512 = googletest_sha512,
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
					"zoi:@core/nlohmann-json",
					"zoi:@core/ninja",
					"zoi:@core/patch",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
		},
	},
})

local src = "cppdap-dap-" .. version .. "-a"

function prepare()
	-- Upstream commits after the release, as Arch Linux applies them: build
	-- a shared library, and build with GCC 15.
	sh.run(
		[[
		cd "$SRC"
		patch -Np1 -i "$PKGLUADIR/patches/0001-cmake-allow-to-build-dynamic-lib.patch"
		patch -Np1 -i "$PKGLUADIR/patches/0002-include-stdint-h-for-gcc-15.patch"
		# GCC 16: the same for the tests.
		sed -i '0,/^#include/s//#include <cstdint>\n&/' src/*_test.cpp
		sed -i '1i #include <cstdint>' "../googletest-$GT"/googletest/src/*.cc
	]],
		{ SRC = src, GT = googletest_commit }
	)
end

function build()
	-- The CMake file builds the tests only where googletest looks like a
	-- checked-out submodule (has a .git). Made here, not in prepare(): the
	-- source bundle does not keep it.
	sh.run([[touch "googletest-$GT/.git"]], { GT = googletest_commit })
	cmake.configure(src, "build", {
		"-DCPPDAP_USE_EXTERNAL_NLOHMANN_JSON_PACKAGE=ON",
		"-DBUILD_SHARED_LIBS=ON",
		"-DCPPDAP_BUILD_TESTS=ON",
		"-DCPPDAP_GOOGLETEST_DIR=" .. BUILD_DIR .. "/googletest-" .. googletest_commit,
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's unit tests (types, JSON, sessions, sockets on loopback);
	-- then a program built against the staged headers and library
	-- serializes a protocol message.
	sh.run([[LD_LIBRARY_PATH="$PWD/build" build/cppdap-unittests]])
	sh.run([[
		w="$(mktemp -d "$PWD/cppdap-test.XXXXXX")"
		cd "$w"
		cat > t.cpp <<'CPP'
#include <dap/protocol.h>
#include <dap/typeof.h>
#include <iostream>
int main()
{
	dap::InitializeRequest req;
	req.clientName = "zoi";
	return req.clientName.value("") == "zoi" ? 0 : 1;
}
CPP
		g++ -std=c++17 -I"$ROOT/usr/include" t.cpp -o t -L"$ROOT/usr/lib" -lcppdap
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
