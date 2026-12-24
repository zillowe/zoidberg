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
	sources = {
		{
			url = "https://github.com/nlohmann/json/archive/v" .. version .. "/nlohmann_json-" .. version .. ".tar.gz",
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
					"zoi:@core/make",
					"zoi:@core/patch",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	-- Upstream fixes after the release, as Arch Linux applies them.
	cmd(
		[[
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
	-- Upstream's tests need a separate test-data download. A program
	-- built with the staged headers parses JSON, converts a struct to and
	-- from it, and serializes it back; the CMake package names the version.
	cmd(
		[=[
		test -f "$ROOT/usr/include/nlohmann/json.hpp"
		find "$ROOT/usr" -name nlohmann_json.pc | grep -q .
		grep -rqF "$VER" "$ROOT"/usr/share/cmake/nlohmann_json/nlohmann_jsonConfigVersion.cmake
		w="$(mktemp -d "$PWD/json-test.XXXXXX")"
		cat > "$w/t.cpp" <<'CPP'
#include <nlohmann/json.hpp>
#include <string>
#include <vector>
struct pkg {
	std::string name;
	std::vector<int> version;
};
NLOHMANN_DEFINE_TYPE_NON_INTRUSIVE(pkg, name, version)
int main()
{
	auto j = nlohmann::json::parse(R"({"name": "zoi", "version": [1, 36, 0]})");
	auto p = j.get<pkg>();
	if (p.name != "zoi" || p.version.size() != 3 || p.version[1] != 36)
		return 1;
	p.version[2] = 1;
	nlohmann::json out = p;
	if (out.dump() != R"({"name":"zoi","version":[1,36,1]})")
		return 2;
	try {
		(void)nlohmann::json::parse("{bad");
		return 3;
	} catch (const nlohmann::json::parse_error &) {
	}
	return 0;
}
CPP
		g++ -std=c++17 -I"$ROOT/usr/include" "$w/t.cpp" -o "$w/t"
		"$w/t"
		rm -rf "$w"
	]=],
		opts
	)
	return true
end
