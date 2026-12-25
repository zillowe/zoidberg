local version = ZOI.VERSION or "1.4.0"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest (SHA512; Gentoo also checks the
-- release's OpenPGP signature by Jan Wassenberg) for upstream's release
-- tarball.
local sha512 =
	"f3859e5ec2afde7798407a7eef46a48418e4b3b26dc48d5802930aaba040bd627403d0c0e8bae7d43cdd29b3bd5a9abcc2f0c528067eae444195aea46f6669a9"

-- As Arch Linux builds it (CMake, shared, the system GoogleTest), with
-- upstream's tests. core/libjxl links it.

metadata({
	name = "highway",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Performance-portable, length-agnostic SIMD with runtime dispatch",
	website = "https://google.github.io/highway/",
	git = "https://github.com/google/highway",
	license = "Apache-2.0 OR BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Google and the Highway contributors",
		website = "https://github.com/google/highway",
	},
	-- main: libhwy, libhwy_contrib and libhwy_test (.so.1)
	-- dev: the headers, .so links, pkg-config and CMake files
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libhwy.so", "libhwy_contrib.so", "libhwy_test.so" },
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
			libs = { "libhwy.so.1", "libhwy_contrib.so.1" },
			hints = { dnf = "highway", pacman = "highway", apt = "libhwy1t64" },
		},
	},
	tags = { "c++", "library", "simd" },
	sources = {
		{
			url = "https://github.com/google/highway/releases/download/"
				.. version
				.. "/highway-"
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
					"zoi:@core/gtest:dev",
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
					-- libhwy_test links GoogleTest
					"zoi:@core/gtest",
				},
			},
			dev = {
				required = {
					"zoi:@core/highway",
				},
			},
		},
	},
})

local src = "highway-" .. version

function build()
	once.run("built", function()
		-- The tests, each compiled for every SIMD target, take several GB of
		-- memory apiece: they go without debugging information, and what
		-- still runs out of memory is compiled again one at a time.
		sh.run(
			[[
			sed -i 's/ PRIVATE -DHWY_IS_TEST=1)/ PRIVATE -DHWY_IS_TEST=1 -g0)/' "$SRC/CMakeLists.txt"
			grep -q 'HWY_IS_TEST=1 -g0' "$SRC/CMakeLists.txt"
			cmake -S "$SRC" -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib \
				-DCMAKE_BUILD_TYPE=None -DBUILD_SHARED_LIBS=ON -DHWY_SYSTEM_GTEST=ON \
				-DHWY_WARNINGS_ARE_ERRORS=OFF -Wno-dev
			cmake --build build -j"$(nproc)" || cmake --build build -j1
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files.
	sh.run([[DESTDIR="$ROOT" cmake --install build]])
	if sub == "main" then
		files.keep({ "usr/lib/lib*.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/lib*.so", "usr/lib/pkgconfig", "usr/lib/cmake" })
	end

	zlicense(src .. "/LICENSE")
	zlicense(src .. "/LICENSE-BSD3")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (every SIMD target the build machine has).
		main = [[
			ctest --test-dir build --output-on-failure -j"$(nproc)"
			test -e "$ROOT/usr/lib/libhwy.so.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/hwy/highway.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libhwy)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
