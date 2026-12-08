local version = ZOI.VERSION or "1.58.0"
-- Upstream publishes no release tarball and does not sign releases: this is
-- the GitHub archive of the dap-<version>-a tag Arch Linux builds.
local sha512 = "36f31cf7b90190820f5a5b7df679a3ca1a4f51b58a7a4c46f85c7b55b0ad9dbeba3436992b5eb8a3fd4499fc38bbf2b16f834f5f1989717f151abf13c262c747"

metadata({
	name = "cppdap",
	repo = "core",
	version = version,
	revision = "1",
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
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/nlohmann-json",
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	-- Upstream commits after the release, as Arch Linux applies them: build
	-- a shared library, and build with GCC 15.
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/google/cppdap/archive/refs/tags/dap-$VER-a.tar.gz" \
			-o "cppdap-dap-$VER-a.tar.gz"
		echo "$SHA512  cppdap-dap-$VER-a.tar.gz" | sha512sum -c -
		tar -xf "cppdap-dap-$VER-a.tar.gz"
		cd "cppdap-dap-$VER-a"
		patch -Np1 -i "$PKGLUADIR/patches/0001-cmake-allow-to-build-dynamic-lib.patch"
		patch -Np1 -i "$PKGLUADIR/patches/0002-include-stdint-h-for-gcc-15.patch"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cmake -B build -S "cppdap-dap-$VER-a" \
			-D CMAKE_INSTALL_PREFIX=/usr \
			-D CMAKE_BUILD_TYPE=None \
			-D CPPDAP_USE_EXTERNAL_NLOHMANN_JSON_PACKAGE=ON \
			-D BUILD_SHARED_LIBS=ON
		cmake --build build
	]],
		opts
	)
end

function package()
	cmd([[DESTDIR="$ROOT" cmake --install build]], opts)
	zlicense("cppdap-dap-" .. version .. "-a/LICENSE")
end

function test()
	cmd(
		[[
		test -f "$ROOT/usr/include/dap/protocol.h"
		ls "$ROOT"/usr/lib/libcppdap.so*
	]],
		opts
	)
	return true
end
