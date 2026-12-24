local version = ZOI.VERSION or "12.2.1"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
local sha512 =
	"8b89740931af92f898ce2ce5ec312275acb2ec1175991360e0058132b487f4afe4fe16057bcde87d666173a707cb846c7d538e5dd2a99b3ddf19250f4b1a4f81"
-- Upstream publishes no signature. The hash matches Alpine Linux's APKBUILD
-- (Arch Linux builds 12.2.0 from the git tag).

-- As Arch Linux builds it: the shared library and its tests (with the
-- copy of googletest fmt bundles for them), without the documentation
-- (mkdocs; Arch's fmt-docs).

metadata({
	name = "fmt",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Open-source formatting library for C++",
	website = "https://fmt.dev/",
	git = "https://github.com/fmtlib/fmt",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Victor Zverovich and the fmt contributors",
		website = "https://github.com/fmtlib/fmt",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	provides = { "libfmt.so" },
	tags = { "cpp", "library", "formatting" },
	sources = {
		{
			url = "https://github.com/fmtlib/fmt/releases/download/" .. version .. "/fmt-" .. version .. ".zip",
			sha512 = sha512,
			extract = false,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/unzip",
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

local src = "fmt-" .. version

function prepare()
	sh.run([[unzip -q "$SRC.zip"]], { SRC = src })
end

function build()
	cmake.configure(src, "build", {
		"-DBUILD_SHARED_LIBS=ON",
		"-DFMT_TEST=ON",
		"-DFMT_DOC=OFF",
		"-Wno-dev",
	})
	cmake.build("build")
end

function package()
	sh.run([[DESTDIR="$ROOT" cmake --install build --component fmt_core]])
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests, as Arch Linux runs them; then a program built
	-- against the staged header and library formats a string.
	cmake.test("build")
	sh.run([[
		test -f "$ROOT/usr/lib/pkgconfig/fmt.pc"
		w="$(mktemp -d "$PWD/fmt-test.XXXXXX")"
		cd "$w"
		cat > t.cpp <<'CPP'
#include <fmt/format.h>
int main()
{
	return fmt::format("{}-{:03d}", "zoi", 7) == "zoi-007" ? 0 : 1;
}
CPP
		g++ -std=c++17 -I"$ROOT/usr/include" t.cpp -o t -L"$ROOT/usr/lib" -lfmt
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
