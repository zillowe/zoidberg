local version = ZOI.VERSION or "20260817.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Alpine Linux's sha512sums
-- (Arch Linux's sha256sums list the same archive). Upstream publishes no
-- signature.
local sha512 =
	"27e2db9269aff1c114c3fd26e501fcc186678102326f580a81c4c04392175523eb13967ffa36a43acfdf92498377d80d849558cf0c341fae1f83e677ab87a08e"

-- As Arch Linux builds it: shared libraries, C++17 and NDEBUG (so programs
-- built with or without NDEBUG see the same ABI). main has the libabsl_*
-- libraries; dev the headers, .so links, CMake and pkg-config files.
-- Upstream's tests and test helpers are built against @core/gtest and the
-- tests run, as in Arch Linux; Arch Linux's patch (patches/, from its
-- repository) installs absl::scoped_mock_log, which protobuf's tests use,
-- so the libraries link GoogleMock. test() also builds a program against
-- the staged headers and libraries.

metadata({
	name = "abseil-cpp",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Abseil: C++ library code that augments the C++ standard library",
	website = "https://abseil.io/",
	git = "https://github.com/abseil/abseil-cpp",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Google and the Abseil authors",
		website = "https://abseil.io/",
	},
	-- main: the libabsl_*.so shared libraries
	-- dev: the headers, .so links, CMake package and pkg-config files
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = {},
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
			hints = { dnf = "abseil-cpp", pacman = "abseil-cpp" },
		},
	},
	tags = {
		"c++",
		"library",
		"google",
	},
	sources = {
		{
			url = "https://github.com/abseil/abseil-cpp/archive/"
				.. version
				.. "/abseil-cpp-"
				.. version
				.. ".tar.gz",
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
					-- the tests and absl::scoped_mock_log
					"zoi:@core/gtest:dev",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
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
					-- libabsl_scoped_mock_log links GoogleMock (as Arch Linux).
					"zoi:@core/gtest",
				},
			},
			dev = {
				required = {
					"zoi:@main/abseil-cpp",
				},
			},
		},
	},
})

local src = "abseil-cpp-" .. version
local dev_files = { "usr/include", "usr/lib/libabsl_*.so", "usr/lib/cmake", "usr/lib/pkgconfig" }

function prepare()
	-- Arch Linux's scoped-mock-log.patch: drops TESTONLY from
	-- absl::scoped_mock_log so it is installed.
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/scoped-mock-log.patch"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run([[
			export CXXFLAGS="${CXXFLAGS:-} -DNDEBUG"
			cmake -S "$SRC" -B build -G Ninja \
				-DCMAKE_INSTALL_PREFIX=/usr \
				-DCMAKE_INSTALL_LIBDIR=lib \
				-DCMAKE_BUILD_TYPE=None \
				-DCMAKE_CXX_STANDARD=17 \
				-DBUILD_SHARED_LIBS=ON \
				-DABSL_PROPAGATE_CXX_STD=ON \
				-DABSL_BUILD_TEST_HELPERS=ON \
				-DABSL_USE_EXTERNAL_GOOGLETEST=ON \
				-DABSL_FIND_GOOGLETEST=ON \
				-DABSL_BUILD_TESTING=ON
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
		-- Upstream's tests (Arch Linux's check()), then a program using
		-- absl::StrCat, built against the sources' headers and run with the
		-- staged libraries.
		main = [[
			ctest --test-dir build --output-on-failure -j"$(nproc)"
			ls "$ROOT"/usr/lib/libabsl_scoped_mock_log.so.* >/dev/null
			ls "$ROOT"/usr/lib/libabsl_strings.so.* >/dev/null
			cat > t.cc <<'EOF'
#include <absl/strings/str_cat.h>
#include <iostream>
int main() { std::cout << absl::StrCat("ab", 1, "c") << '\n'; }
EOF
			c++ -std=c++17 -DNDEBUG -I"$SRC" t.cc -o t $(find build -name 'libabsl_*.so')
			test "$(LD_LIBRARY_PATH="$ROOT/usr/lib" ./t)" = "ab1c"
			rm t.cc t
		]],
		dev = [[
			test -f "$ROOT/usr/include/absl/strings/str_cat.h"
			test -f "$ROOT/usr/lib/cmake/absl/abslConfig.cmake"
			test -f "$ROOT/usr/include/absl/log/scoped_mock_log.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" absl_strings absl_base
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
