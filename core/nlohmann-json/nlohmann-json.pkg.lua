local version = ZOI.VERSION or "3.12.0"
-- The GitHub archive of the v<version> tag, which Arch Linux's patches apply
-- to (the smaller signed json.tar.xz lacks the tests they also change). The
-- hash matches Gentoo's Manifest.
local sha512 = "6cc1e86261f8fac21cc17a33da3b6b3c3cd5c116755651642af3c9e99bb3538fd42c1bd50397a77c8fb6821bc62d90e6b91bcdde77a78f58f2416c62fc53b97d"

metadata({
	name = "nlohmann-json",
	repo = "core",
	version = version,
	revision = "1",
	description = "JSON for Modern C++",
	website = "https://json.nlohmann.me/",
	git = "https://github.com/nlohmann/json",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Niels Lohmann",
		website = "https://nlohmann.me/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "cpp", "library", "json", "header-only" },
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
					"zoi:@core/patch",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	-- Upstream fixes after the release, as Arch Linux applies them.
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/nlohmann/json/archive/v$VER/nlohmann_json-$VER.tar.gz" \
			-o "nlohmann_json-$VER.tar.gz"
		echo "$SHA512  nlohmann_json-$VER.tar.gz" | sha512sum -c -
		tar -xf "nlohmann_json-$VER.tar.gz"
		cd "json-$VER"
		patch -Np1 -i "$PKGLUADIR/patches/0001-provide-fallback-for-missing-char8_t-support.patch"
		patch -Np1 -i "$PKGLUADIR/patches/0002-fix-conversion-to-std-optional.patch"
	]],
		opts
	)
end

function build()
	-- A header-only library: this only generates the CMake and pkg-config
	-- files. The tests need a separate test-data download and are not built.
	cmd(
		[[
		cmake -B build -S "json-$VER" \
			-D BUILD_TESTING=OFF \
			-D CMAKE_BUILD_TYPE=None \
			-D CMAKE_INSTALL_PREFIX=/usr \
			-D CMAKE_INSTALL_LIBDIR=/usr/lib \
			-D JSON_BuildTests=OFF \
			-D JSON_MultipleHeaders=ON \
			-W no-dev
		cmake --build build
	]],
		opts
	)
end

function package()
	cmd([[DESTDIR="$ROOT" cmake --install build]], opts)
	zdoc("json-" .. version .. "/README.md")
	zlicense("json-" .. version .. "/LICENSE.MIT")
end

function test()
	cmd(
		[[
		test -f "$ROOT/usr/include/nlohmann/json.hpp"
		find "$ROOT/usr" -name nlohmann_json.pc | grep -q .
	]],
		opts
	)
	return true
end
