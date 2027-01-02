local version = ZOI.VERSION or "10.0.0"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the v<version> tag (upstream publishes no tarball of
-- its own); hashed from a download: no distribution publishes a
-- hash of it. Upstream signs nothing.
local sha256 = "f97b9cded54ac8f3b25b77e8c338b16bb731332345a8ca8c456755df1286e77f"

-- Glaze, a header-only C++23 library for JSON, BEVE, CSV, TOML and other
-- formats with compile-time reflection, as Arch Linux packages it: the
-- headers and the CMake package (find_package(glaze), in /usr/share/glaze),
-- with upstream's defaults (no SSL, Erlang or C++26 reflection support;
-- SIMD paths chosen by the consumer's compiler flags). Vicinae's source
-- build uses it (USE_SYSTEM_GLAZE): Vicinae fetches v7.2.0 itself, but
-- builds with 9.x since this release renamed a lambda that collided with
-- Qt's emit macro (glaze PR 2977; nixpkgs builds Vicinae on glaze 9).
-- Upstream's tests fetch their test framework at configure time and are
-- not built (as Arch Linux); test() compiles a program against the staged
-- headers.

metadata({
	name = "glaze",
	repo = "main",
	version = version,
	revision = "1",
	description = "An Extremely fast, In-Memory JSON and Interface Library for Modern C++",
	website = "https://stephenberry.github.io/glaze/",
	git = "https://github.com/stephenberry/glaze",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Stephen Berry and the Glaze contributors",
		website = "https://github.com/stephenberry/glaze",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "cpp", "library", "json", "header-only", "reflection" },
	sources = {
		{
			url = "https://github.com/stephenberry/glaze/archive/v" .. version .. "/glaze-" .. version .. ".tar.gz",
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

local src = "glaze-" .. version

function build()
	-- A header-only library: this only generates the CMake package.
	cmake.configure(src, "build", {
		"-DBUILD_TESTING=OFF",
		"-Dglaze_DEVELOPER_MODE=OFF",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- A program built with the staged headers (C++23, as upstream
	-- requires) writes a struct as JSON and reads it back; the CMake
	-- package names the version.
	sh.run(
		[=[
		test -f "$ROOT/usr/include/glaze/glaze.hpp"
		grep -qF "$VER" "$ROOT/usr/share/glaze/glazeConfigVersion.cmake"
		w="$(mktemp -d "$PWD/glaze-test.XXXXXX")"
		cat > "$w/t.cpp" <<'CPP'
#include <glaze/glaze.hpp>
#include <string>
#include <vector>
struct pkg {
	std::string name;
	std::vector<int> version;
};
int main()
{
	pkg p{"zoi", {1, 36, 0}};
	auto json = glz::write_json(p);
	if (!json || *json != R"({"name":"zoi","version":[1,36,0]})")
		return 1;
	pkg q{};
	if (glz::read_json(q, *json) || q.name != "zoi" || q.version.size() != 3)
		return 2;
	return 0;
}
CPP
		g++ -std=c++23 -O1 -I"$ROOT/usr/include" "$w/t.cpp" -o "$w/t"
		"$w/t"
		rm -rf "$w"
	]=],
		{ VER = version }
	)
	return true
end
