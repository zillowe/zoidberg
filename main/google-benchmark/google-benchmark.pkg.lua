local version = ZOI.VERSION or "1.10.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Fedora's sources file and
-- Alpine Linux's APKBUILD (sha512; Arch Linux pins it by sha256). Upstream
-- signs nothing.
local sha512 =
	"a75672db9ae72a54bb5436c3c16b2eb186eec45ef6b8b5bd0ffbc62a150bd7b8aaeeb937239d166492306b3f3c36a244be5a73253d697d24cc50961def500e0f"

-- Google Benchmark, the C++ microbenchmark library, as Arch Linux's
-- benchmark builds it: shared libbenchmark and libbenchmark_main with LTO
-- and NDEBUG, the CMake package, pkg-config files and the compare.py tools.
-- Upstream's own benchmark tests are timing-sensitive and Arch Linux runs
-- none: test() runs a benchmark linked against the staged libraries.
-- @main/re2 builds its tests and benchmarks with it.
--   main: libbenchmark.so.1, libbenchmark_main.so.1
--   dev:  the headers, the .so links, CMake and pkg-config files, docs

metadata({
	name = "google-benchmark",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Microbenchmark support library for C++",
	website = "https://github.com/google/benchmark",
	git = "https://github.com/google/benchmark",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Google and the benchmark contributors",
		website = "https://github.com/google/benchmark",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libbenchmark.so", "libbenchmark_main.so" },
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
			libs = { "libbenchmark.so.1" },
			hints = { dnf = "google-benchmark", pacman = "benchmark", apt = "libbenchmark1.8.3" },
		},
	},
	tags = { "c++", "library", "benchmark", "testing" },
	sources = {
		{
			url = "https://github.com/google/benchmark/archive/v" .. version .. "/benchmark-" .. version .. ".tar.gz",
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
					"zoi:@main/google-benchmark",
				},
			},
		},
	},
})

local src = "benchmark-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libbenchmark.so",
	"usr/lib/libbenchmark_main.so",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
	"usr/share/doc",
}

function build()
	once.run("built", function()
		sh.run(
			[[
			export CXXFLAGS="${CXXFLAGS:-} -DNDEBUG"
			cmake -S "$SRC" -B build -G Ninja \
				-DCMAKE_BUILD_TYPE=None \
				-DCMAKE_INSTALL_PREFIX=/usr \
				-DCMAKE_INSTALL_LIBDIR=lib \
				-DBUILD_SHARED_LIBS=ON \
				-DBENCHMARK_ENABLE_LTO=ON \
				-DBENCHMARK_ENABLE_TESTING=OFF \
				-DBENCHMARK_ENABLE_GTEST_TESTS=OFF \
				-Wno-dev
		]],
			{ SRC = src }
		)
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
		-- A benchmark linked against the staged libraries and run once.
		main = [[
			test -e "$ROOT/usr/lib/libbenchmark.so.1"
			cat > b.cpp <<'EOF'
#include <benchmark/benchmark.h>
#include <string>
static void BM_concat(benchmark::State &s) {
	for (auto _ : s) {
		std::string x = std::string("zo") + "i";
		benchmark::DoNotOptimize(x);
	}
}
BENCHMARK(BM_concat);
EOF
			c++ -std=c++17 b.cpp -o b -I"$SRC/include" "$ROOT/usr/lib/libbenchmark_main.so.1" "$ROOT/usr/lib/libbenchmark.so.1"
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./b --benchmark_min_time=0.001s | grep -q BM_concat
			rm b.cpp b
		]],
		dev = [[
			test -f "$ROOT/usr/include/benchmark/benchmark.h"
			test -f "$ROOT/usr/lib/cmake/benchmark/benchmarkConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion benchmark)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
