local version = ZOI.VERSION or "4.1.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Alpine Linux's APKBUILD
-- (sha512). Arch Linux pins the same archive by b2sum. Upstream signs
-- nothing.
local sha512 =
	"a755608c8f4be9116365ee73e1154139c5fd93e441310ace19a5974b2f7a6b9923206fa686f9a9a9c9759fbf2b5b726f08bd8bf8606cb076c7ba335672176538"

-- Ada, the WHATWG URL parser Node.js uses, as Arch Linux builds it: the
-- shared library (Release build), its headers and CMake package. Upstream's
-- tests fetch GoogleTest and simdjson through CPM (Arch Linux runs none);
-- test() parses URLs with the staged library. @core/nodejs links it
-- (--shared-ada).
--   main: libada.so.*
--   dev:  the headers, libada.so and the CMake package

metadata({
	name = "ada",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "WHATWG-compliant and fast URL parser written in modern C++",
	website = "https://www.ada-url.com/",
	git = "https://github.com/ada-url/ada",
	license = "Apache-2.0 OR MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Yagiz Nizipli, Daniel Lemire and the Ada contributors",
		website = "https://github.com/ada-url/ada",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libada.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			hints = { dnf = "ada", pacman = "ada" },
		},
	},
	tags = { "c++", "library", "url", "parser", "web" },
	sources = {
		{
			url = "https://github.com/ada-url/ada/archive/v" .. version .. "/ada-" .. version .. ".tar.gz",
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
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/ada",
				},
			},
		},
	},
})

local src = "ada-" .. version
local dev_files = { "usr/include", "usr/lib/libada.so", "usr/lib/cmake", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_BUILD_TYPE=Release",
			"-DCMAKE_INSTALL_LIBDIR=lib",
			"-DBUILD_SHARED_LIBS=ON",
			"-DADA_TESTING=OFF",
			"-DADA_BENCHMARKS=OFF",
			"-DADA_TOOLS=OFF",
			"-Wno-dev",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE-APACHE")
	zlicense(src .. "/LICENSE-MIT")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- WHATWG parsing (normalisation, IDNA host, relative resolution)
		-- through the staged library.
		main = [[
			ls "$ROOT"/usr/lib/libada.so.* >/dev/null
			cat > t.cpp <<'EOF'
#include <ada.h>
#include <string_view>
int main() {
	auto u = ada::parse<ada::url_aggregator>("HTTPS://Example.COM:443/a/../b?q#f");
	if (!u || u->get_href() != "https://example.com/b?q#f")
		return 1;
	auto base = ada::parse<ada::url_aggregator>("https://example.com/x/y");
	auto rel = ada::parse<ada::url_aggregator>("../z", &*base);
	if (!rel || rel->get_pathname() != "/z")
		return 2;
	auto idn = ada::parse<ada::url_aggregator>("https://b\xc3\xbc" "cher.example/");
	return idn && idn->get_hostname() == "xn--bcher-kva.example" ? 0 : 3;
}
EOF
			c++ -std=c++20 t.cpp -o t -I"$SRC/include" "$(ls "$ROOT"/usr/lib/libada.so.* | head -n 1)"
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			rm t.cpp t
		]],
		dev = [[
			test -f "$ROOT/usr/include/ada.h"
			test -L "$ROOT/usr/lib/libada.so"
			ls "$ROOT"/usr/lib/cmake/ada/*.cmake >/dev/null
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
