-- Snapshot version: pytorch/cpuinfo has never published a release.
-- f858c30 (2025-11-14) is the commit Fedora packages. Written as other
-- Zoidberg snapshots are (0+git<date>): Zoi's version check does not take
-- the guidelines' "^".
local version = ZOI.VERSION or "0+git20251114"
local commit = "f858c30bcb16f8effd5ff46996f0514539e17abc"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of that commit; the hash matches Fedora's sources file
-- (SHA512, cpuinfo-f858c30.tar.gz). Upstream signs nothing.
local sha512 =
	"cd7c0c1ea59fac69f2746f65f59656798eeb87410c304ac9d3b3d26ebea4f4124d1426c10fb4b87ff5f93f367ea10d63337f519ee3c3f8fefbb4b7ebf6438130"

-- cpuinfo, PyTorch's library for detecting the host CPU (instruction set
-- extensions, microarchitecture, caches and topology), as Arch Linux
-- builds it: the shared library (upstream gives it no soname version, so
-- Arch Linux ships one package and so does this), its header, CMake
-- package and pkg-config file, and the cpu-info, isa-info, cache-info and
-- cpuid-dump tools. Upstream's unit tests are built against @core/gtest
-- and run, as Arch Linux runs them; the micro-benchmarks (Google
-- Benchmark, which Arch Linux deletes again) and the mock tests are not
-- built. ONNX Runtime (@main/onnxruntime) links it instead of a bundled
-- copy. ONNX Runtime patches its bundled copy (a /proc/cpuinfo fallback
-- for containers without sysfs, and reference-counted deinitialisation);
-- like Fedora's and Debian's cpuinfo, this one is upstream's, where
-- cpuinfo_deinitialize() does nothing.

metadata({
	name = "cpuinfo",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "CPU INFOrmation library: detects the host CPU's features, caches and topology",
	website = "https://github.com/pytorch/cpuinfo",
	git = "https://github.com/pytorch/cpuinfo",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Marat Dukhan and the PyTorch contributors",
		website = "https://github.com/pytorch/cpuinfo",
	},
	-- cpuid-dump is built on x86 only, so it is not listed.
	bins = { "cache-info", "cpu-info", "isa-info" },
	provides = { "libcpuinfo.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "cpu-info", "isa-info" },
		hints = { dnf = "cpuinfo", pacman = "cpuinfo", apt = "libcpuinfo-dev" },
	},
	tags = { "c", "library", "cpu", "hardware" },
	sources = {
		{
			url = "https://github.com/pytorch/cpuinfo/archive/" .. commit .. "/cpuinfo-" .. commit:sub(1, 7) .. ".tar.gz",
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
					"zoi:@core/gtest:dev",
					"zoi:@core/ninja",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
	test = {
		required = {
			"zoi:@core/pkgconf",
		},
	},
})

local src = "cpuinfo-" .. commit

function build()
	-- GoogleTest 1.17 and later need C++17; the unit tests ask for C++14.
	sh.run(
		[[
		sed -i 's/CXX_STANDARD 14/CXX_STANDARD 17/' "$SRC/CMakeLists.txt"
		grep -q 'CXX_STANDARD 17' "$SRC/CMakeLists.txt"
	]],
		{ SRC = src }
	)
	cmake.configure(src, "build", {
		"-DBUILD_SHARED_LIBS=ON",
		"-DUSE_SYSTEM_GOOGLETEST=ON",
		"-DCPUINFO_BUILD_UNIT_TESTS=ON",
		"-DCPUINFO_BUILD_MOCK_TESTS=OFF",
		"-DCPUINFO_BUILD_BENCHMARKS=OFF",
		"-Wno-dev",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zdoc(src .. "/README.md")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's unit tests (Arch Linux's check()); then the staged tools
	-- describe the build host's CPU, and a program built through the staged
	-- CMake package reads it too. CORE.known_uarch is left out: it fails on
	-- CPUs newer than this snapshot, such as some of the CI's.
	sh.run([[GTEST_FILTER=-CORE.known_uarch ctest --test-dir build --output-on-failure -j"$(nproc)"]])
	sh.run([=[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/cpu-info" | grep -q 'Packages:'
		"$ROOT/usr/bin/isa-info" >/dev/null
		"$ROOT/usr/bin/cache-info" >/dev/null
		pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --exists libcpuinfo
		t="$(mktemp -d)"
		cat > "$t/t.c" <<'C'
#include <cpuinfo.h>
#include <stdio.h>
int main(void)
{
	if (!cpuinfo_initialize())
		return 1;
	if (cpuinfo_get_processors_count() == 0 || cpuinfo_get_package(0) == NULL)
		return 2;
	printf("%s\n", cpuinfo_get_package(0)->name);
	cpuinfo_deinitialize();
	return 0;
}
C
		cat > "$t/CMakeLists.txt" <<'EOF'
cmake_minimum_required(VERSION 3.16)
project(zoiprobe LANGUAGES C)
find_package(cpuinfo CONFIG REQUIRED)
add_executable(t t.c)
target_link_libraries(t PRIVATE cpuinfo::cpuinfo)
EOF
		cmake -S "$t" -B "$t/b" -G Ninja -DCMAKE_PREFIX_PATH="$ROOT/usr"
		cmake --build "$t/b"
		"$t/b/t"
		rm -r "$t"
	]=])
	return true
end
