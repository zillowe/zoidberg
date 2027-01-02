local version = ZOI.VERSION or "1.18.0"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512) for GitHub's archive of
-- the tag. Upstream publishes no signature.
local sha512 =
	"ba0f5769ccf34acf1bc72d1f7e9ffb8202176d02b64f6f3d9047accfc0cf9026ff5a653d24935e2705fff8709566676452616c93ca0ca6277f1e21d79b58a10a"

-- GoogleTest and GoogleMock, as Arch Linux builds them (CMake, shared
-- libraries, both installed), with upstream's own tests (the two that fail
-- in a sandbox skipped, as Gentoo). The system copy that core/highway,
-- core/libjxl and core/snappy build their tests against.

metadata({
	name = "gtest",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Google's C++ test framework (GoogleTest and GoogleMock)",
	website = "https://github.com/google/googletest",
	git = "https://github.com/google/googletest",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Google and the GoogleTest contributors",
		website = "https://google.github.io/googletest/",
	},
	-- main: libgtest, libgtest_main, libgmock and libgmock_main
	-- dev: the headers, .so links, pkg-config and CMake files
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libgtest.so", "libgtest_main.so", "libgmock.so", "libgmock_main.so" },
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
			libs = { "libgtest.so." .. version, "libgmock.so." .. version },
			hints = { dnf = "gtest", pacman = "gtest", apt = "libgtest-dev" },
		},
	},
	tags = { "c++", "library", "testing" },
	sources = {
		{
			url = "https://github.com/google/googletest/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "gtest-" .. version .. ".tar.gz",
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
					-- upstream's tests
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
					"zoi:@core/gtest",
				},
			},
		},
	},
})

local src = "googletest-" .. version

function build()
	once.run("built", function()
		sh.run(
			[[
			cmake -S "$SRC" -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib \
				-DCMAKE_BUILD_TYPE=None -DBUILD_SHARED_LIBS=ON -DBUILD_GMOCK=ON -DINSTALL_GTEST=ON \
				-Dgtest_build_tests=ON -Dgmock_build_tests=ON
			cmake --build build -j"$(nproc)"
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
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			ctest --test-dir build --output-on-failure -j"$(nproc)" -E 'googletest-(death-test|port)-test'
			test -e "$ROOT/usr/lib/libgtest.so.$VER"
			test -e "$ROOT/usr/lib/libgmock.so.$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/gtest/gtest.h"
			test -f "$ROOT/usr/include/gmock/gmock.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gtest)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/GTest/GTestConfig.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
