local version = ZOI.VERSION or "3.2.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v3.2.1 tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Upstream signs nothing. Arch Linux builds the git
-- tag of 3.2.2, for which no archive hash is published.
local sha512 =
	"41ca044dcc7e404d5d3b052a85a650713bd31950a010a14658e25b1d065fffa16239cb93d2b00845d4e8443169ae50a91ad36080305f1be93e53ed481603a78b"

-- Meta's flexbox layout engine, which fcitx5's classic UI (@main/fcitx5)
-- lays out its candidate window with, as Arch Linux builds it: yogacore
-- as a shared library (upstream builds a static archive; Arch Linux's sed)
-- and the tests on the system's GoogleTest instead of a download (Arch
-- Linux's other sed), run in test(). upstream gives the library no
-- soname version, so it stays in main. Split into main (libyogacore) and
-- dev (headers and the CMake package).

metadata({
	name = "yoga",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Cross-platform layout engine",
	website = "https://www.yogalayout.dev/",
	git = "https://github.com/facebook/yoga",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Meta Platforms, Inc. and the Yoga contributors",
		website = "https://github.com/facebook/yoga",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libyogacore.so" },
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
			hints = { pacman = "yoga" },
		},
	},
	tags = { "c++", "library", "layout", "ui" },
	sources = {
		{
			url = "https://github.com/facebook/yoga/archive/v" .. version .. "/yoga-v" .. version .. ".tar.gz",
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
					"zoi:@core/sed",
					-- The tests.
					"zoi:@core/gtest:dev",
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
					"zoi:@main/yoga",
				},
			},
		},
	},
})

local src = "yoga-" .. version
local dev_files = { "usr/include", "usr/lib/cmake" }

function prepare()
	once.run("prepared", function()
		-- As Arch Linux: the system's GoogleTest instead of fetching one,
		-- and a shared library.
		sh.run(
			[[
			cd "$SRC"
			sed -i '/include(FetchContent)/d; /FetchContent_Declare/,/FetchContent_MakeAvailable/d; s/include(GoogleTest)/include(GoogleTest)\nfind_package(GTest REQUIRED)/' tests/CMakeLists.txt
			sed -i 's/add_library(yogacore STATIC/add_library(yogacore SHARED/' yoga/CMakeLists.txt
			grep -q 'add_library(yogacore SHARED' yoga/CMakeLists.txt
			# GCC 16 warns (array-bounds) about std::vector in a test.
			sed -i '/^ *-Werror$/d' cmake/project-defaults.cmake
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DBUILD_FUZZ_TESTS=OFF" })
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
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- library.
		main = [[
			./build/tests/yogatests
			readelf -d "$ROOT/usr/lib/libyogacore.so" | grep -q 'libstdc++'
		]],
		dev = [[
			test -f "$ROOT/usr/include/yoga/Yoga.h"
			ls "$ROOT"/usr/lib/cmake/yoga/yogaConfig.cmake >/dev/null
		]],
	}
	sh.run(checks[sub])
	return true
end
