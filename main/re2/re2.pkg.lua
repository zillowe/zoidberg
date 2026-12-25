local version = ZOI.VERSION or "2026.12.08"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the 2026-12-08 tag; the hash matches Alpine Linux's
-- sha512sums and Fedora's sources file. Upstream publishes no signature.
local sha512 =
	"9770b3b58290c6a7bf6339fb29b30f56713dea81d04769a11ebfb4f5ef12d3b16f888f1a54753e487fccf6bc7f05d50041324d0b4914c12f0840d323ab6ec927"

-- Tags are dates with dashes (2026-12-08); the version uses dots, as Arch
-- Linux's does.
local tag = version:gsub("%.", "-")

-- As Arch Linux builds it: CMake, shared, against main/abseil-cpp, without
-- ICU (Arch Linux leaves RE2_USE_ICU off). main has libre2.so.N; dev the
-- headers, .so link, CMake package and pkg-config file. Qt WebEngine's
-- Chromium uses it (system re2).
-- Upstream's tests and benchmarks are built (RE2_BUILD_TESTING, with
-- GoogleTest and @main/google-benchmark) and the tests run, as Arch Linux;
-- test() then builds and runs a program against the staged library.

metadata({
	name = "re2",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Fast, safe, thread-friendly regular expression engine",
	website = "https://github.com/google/re2",
	git = "https://github.com/google/re2",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Google and the RE2 contributors",
		website = "https://github.com/google/re2",
	},
	-- main: libre2.so.N
	-- dev: the headers, libre2.so, CMake package and pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libre2.so" },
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
			hints = { dnf = "re2", pacman = "re2", apt = "libre2-11" },
		},
	},
	tags = { "c++", "library", "regex", "google" },
	sources = {
		{
			url = "https://github.com/google/re2/archive/" .. tag .. ".tar.gz",
			name = "re2-" .. tag .. ".tar.gz",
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
					"zoi:@core/pkgconf",
					"zoi:@main/abseil-cpp:dev",
					-- upstream's tests and benchmarks
					"zoi:@core/gtest:dev",
					"zoi:@main/google-benchmark:dev",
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
					"zoi:@main/abseil-cpp",
				},
			},
			dev = {
				required = {
					"zoi:@main/re2",
					"zoi:@main/abseil-cpp:dev",
				},
			},
		},
	},
})

local src = "re2-" .. tag
local dev_files = { "usr/include", "usr/lib/libre2.so", "usr/lib/cmake", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		sh.run([[
			cmake -S "$SRC" -B build -G Ninja -Wno-dev \
				-DCMAKE_INSTALL_PREFIX=/usr \
				-DCMAKE_INSTALL_LIBDIR=lib \
				-DCMAKE_BUILD_TYPE=None \
				-DBUILD_SHARED_LIBS=ON \
				-DRE2_USE_ICU=OFF \
				-DRE2_BUILD_TESTING=ON
		]], { SRC = src })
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
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check()), then a program matching
		-- and extracting with RE2, built against the sources' headers and
		-- run with the staged library.
		main = [[
			ctest --test-dir build --output-on-failure --parallel "$(nproc)"
			ls "$ROOT"/usr/lib/libre2.so.* >/dev/null
			cat > t.cc <<'EOF'
#include <re2/re2.h>
#include <iostream>
#include <string>
int main() {
	std::string word;
	int n = 0;
	if (!RE2::FullMatch("zoi:42", "(\\w+):(\\d+)", &word, &n)) return 1;
	std::cout << word << n << '\n';
}
EOF
			# build/re2.pc lists the abseil libraries libre2 needs.
			c++ -std=c++17 -I"$SRC" t.cc -o t -Lbuild \
				$(pkg-config --with-path=build --libs re2)
			test "$(LD_LIBRARY_PATH="$ROOT/usr/lib" ./t)" = "zoi42"
			rm t.cc t
		]],
		dev = [[
			test -f "$ROOT/usr/include/re2/re2.h"
			test -f "$ROOT/usr/lib/cmake/re2/re2Config.cmake"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" re2
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
