local version = ZOI.VERSION or "5.4.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Arch Linux's PKGBUILD
-- (sha256; no distribution publishes a sha512 for 5.4.1). Upstream signs
-- nothing.
local sha256 = "69441a278d01f834d3af21b6298ed7943afebfd04053b3830d584b2c4149f646"

-- simdjson, the SIMD JSON parser, as Arch Linux builds it: the shared
-- library, its headers and CMake package, and upstream's test suite
-- (developer mode, with nothing downloaded). The parser picks the best
-- SIMD kernel at run time (x86-64 and arm64 alike). @core/nodejs links it
-- (--shared-simdjson).
--   main: libsimdjson.so.*
--   dev:  the headers, libsimdjson.so, the CMake and pkg-config files

metadata({
	name = "simdjson",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Parsing gigabytes of JSON per second",
	website = "https://simdjson.org/",
	git = "https://github.com/simdjson/simdjson",
	license = "Apache-2.0 OR MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Daniel Lemire, Geoff Langdale, John Keiser and the simdjson contributors",
		website = "https://github.com/simdjson/simdjson",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libsimdjson.so" },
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
			hints = { dnf = "simdjson", pacman = "simdjson", apt = "libsimdjson-dev" },
		},
	},
	tags = { "c++", "library", "json", "parser", "simd" },
	sources = {
		{
			url = "https://github.com/simdjson/simdjson/archive/v" .. version .. "/simdjson-" .. version .. ".tar.gz",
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
					-- a few of the tests' scripts
					"zoi:@core/python",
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
					"zoi:@main/simdjson",
				},
			},
		},
	},
})

local src = "simdjson-" .. version
local dev_files = { "usr/include", "usr/lib/libsimdjson.so", "usr/lib/cmake", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		-- GCC 16 warns in a test, and developer mode makes that an error.
		sh.run([[
			grep -rlZ --include=CMakeLists.txt --include='*.cmake' -e -Werror "$SRC" |
				xargs -0 -r sed -i 's/-Werror//g'
		]], { SRC = src })
		cmake.configure(src, "build", {
			"-DCMAKE_INSTALL_LIBDIR=lib",
			"-DBUILD_SHARED_LIBS=ON",
			"-DCPM_USE_LOCAL_PACKAGES=ON",
			"-DSIMDJSON_DEVELOPER_MODE=ON",
			"-DSIMDJSON_ALLOW_DOWNLOADS=OFF",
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

	zlicense(src .. "/LICENSE")
	zlicense(src .. "/LICENSE-MIT")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's test suite (Arch Linux's check()), then a document
		-- parsed with the On-Demand API through the staged library. The
		-- test left out expects a deprecated call not to compile, which
		-- takes the -Werror build() removes.
		main = [[
			ctest --test-dir build --output-on-failure --parallel "$(nproc)" \
				--exclude-regex '^iterate_char_star_should_not_compile$'
			ls "$ROOT"/usr/lib/libsimdjson.so.* >/dev/null
			cat > t.cpp <<'EOF'
#include <simdjson.h>
int main() {
	simdjson::ondemand::parser p;
	simdjson::padded_string s(std::string_view("{\"a\":[1,2,{\"b\":42}]}"));
	auto doc = p.iterate(s);
	int64_t v = doc.at_pointer("/a/2/b").get_int64();
	return v == 42 ? 0 : 1;
}
EOF
			c++ -std=c++17 t.cpp -o t -I"$SRC/include" "$(ls "$ROOT"/usr/lib/libsimdjson.so.* | head -n 1)"
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			rm t.cpp t
		]],
		dev = [[
			test -f "$ROOT/usr/include/simdjson.h"
			test -L "$ROOT/usr/lib/libsimdjson.so"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion simdjson)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
