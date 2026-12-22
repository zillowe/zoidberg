local version = ZOI.VERSION or "1.3.1"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest (SHA512) for GitHub's archive of the
-- tag. Upstream publishes no signature.
local sha512 =
	"315c7f02dedc35be50c85e4dcc14fd1c6ed3f0bbb387cdd935b1c2f489739cb35d3124f39e09a4072306a238b1cbe13011fa02ab9e9a3196088046d6d4b18186"

-- As Arch Linux builds it: CMake, C++23, shared, no benchmarks, with Arch
-- Linux's files (patches/, from its repository): a pkg-config file, the
-- system GoogleTest instead of the missing submodule, and RTTI turned back
-- on (consumers need it). Upstream's tests run against core/gtest.
-- core/ffmpeg links it (--enable-libsnappy).

metadata({
	name = "snappy",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Fast compressor/decompressor library",
	website = "https://google.github.io/snappy/",
	git = "https://github.com/google/snappy",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Google and the Snappy contributors",
		website = "https://github.com/google/snappy",
	},
	-- main: libsnappy.so.1
	-- dev: the headers, libsnappy.so, pkg-config and CMake files
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libsnappy.so" },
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
			libs = { "libsnappy.so.1" },
			hints = { dnf = "snappy", pacman = "snappy", apt = "libsnappy1v5" },
		},
	},
	tags = { "c++", "library", "compression" },
	sources = {
		{
			url = "https://github.com/google/snappy/archive/" .. version .. ".tar.gz",
			name = "snappy-" .. version .. ".tar.gz",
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
					"zoi:@core/patch",
					-- upstream's tests
					"zoi:@core/zlib",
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
					"zoi:@core/snappy",
				},
			},
		},
	},
})

local src = "snappy-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[
			cp "$PKGLUADIR/patches/snappy.pc.in" "$SRC/"
			for p in cmake_add_pkgconfig use_system_gtest reenable_rtti; do
				patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/snappy-$p.patch"
			done
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cmake -S "$SRC" -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib \
				-DCMAKE_BUILD_TYPE=None -DCMAKE_CXX_STANDARD=23 -DBUILD_SHARED_LIBS=ON \
				-DSNAPPY_BUILD_BENCHMARKS=OFF -DSNAPPY_BUILD_TESTS=ON -Wno-dev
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
		files.keep({ "usr/lib/libsnappy.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libsnappy.so", "usr/lib/pkgconfig", "usr/lib/cmake" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			ctest --test-dir build --output-on-failure
			test -e "$ROOT/usr/lib/libsnappy.so.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/snappy-c.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion snappy)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
