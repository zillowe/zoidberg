local version = ZOI.VERSION or "3.1.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Gentoo's Manifest. Arch
-- Linux builds the 3.2.2 git tag, for which no tarball hash is published
-- yet. Upstream publishes no signature.
local sha512 =
	"154a9ed31ef8a9b442f552ce479fd2beb1ebc5c6789fcffa2fbcbbc9ec2bbd57aabcc05cb1dd96d1d72459018524fc1f976dd85d95f2da0bc074fd5fe76ae8dc"

-- As Arch Linux builds it: the readers, the C API and both writer
-- backends (the new one encodes through the system libzint, @main/zint,
-- not the bundled copy; ZXING_DEPENDENCIES=LOCAL so nothing is fetched),
-- with the unit tests (against @core/gtest, found locally) and this
-- difference: without the example programs and the C API's test program
-- (stb, Qt). main has libZXing; dev the headers, .so link, pkg-config and
-- CMake files.

metadata({
	name = "zxing-cpp",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Multi-format 1D and 2D barcode reading and writing library",
	website = "https://github.com/zxing-cpp/zxing-cpp",
	git = "https://github.com/zxing-cpp/zxing-cpp",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Axel Waggershauser and the ZXing authors",
		website = "https://github.com/zxing-cpp/zxing-cpp",
	},
	-- main: libZXing.so.4
	-- dev: the headers, libZXing.so, pkg-config and CMake files
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libZXing.so" },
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
			libs = { "libZXing.so.4" },
			hints = { dnf = "zxing-cpp", pacman = "zxing-cpp", apt = "libzxing4" },
		},
	},
	tags = {
		"c++",
		"library",
		"barcode",
		"qrcode",
	},
	sources = {
		{
			url = "https://github.com/zxing-cpp/zxing-cpp/releases/download/v" .. version .. "/zxing-cpp-" .. version .. ".tar.gz",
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
					-- the unit tests
					"zoi:@core/gtest:dev",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/zint:dev",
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
					"zoi:@main/zint",
				},
			},
			dev = {
				required = {
					"zoi:@main/zxing-cpp",
				},
			},
		},
	},
})

local src = "zxing-cpp-" .. version

function prepare()
	once.run("prepared", function()
		-- wrappers/c is only the C API's test program, which needs stb (not
		-- packaged); the C API itself is part of the library.
		sh.run(
			[[
			sed -i '/add_subdirectory (wrappers\/c)/d' "$SRC/CMakeLists.txt"
			if grep -q 'wrappers/c)' "$SRC/CMakeLists.txt"; then exit 1; fi
		]],
			{ SRC = src }
		)
	end)
end
local dev_files = { "usr/include", "usr/lib/libZXing.so", "usr/lib/pkgconfig", "usr/lib/cmake" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DZXING_READERS=ON",
			"-DZXING_WRITERS=BOTH",
			"-DZXING_USE_BUNDLED_ZINT=OFF",
			"-DZXING_DEPENDENCIES=LOCAL",
			"-DZXING_C_API=ON",
			"-DZXING_EXAMPLES=OFF",
			"-DZXING_EXAMPLES_QT=OFF",
			"-DZXING_UNIT_TESTS=ON",
			"-DZXING_BLACKBOX_TESTS=OFF",
			"-DZXING_PYTHON_MODULE=OFF",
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
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- The unit tests (Arch Linux's check()), then: the staged library
	-- exports the C API GStreamer and others use, and the new writer links
	-- the system libzint.
	local checks = {
		main = [[
			ctest --test-dir build --output-on-failure
			test -e "$ROOT/usr/lib/libZXing.so.4"
			nm -D "$ROOT/usr/lib/libZXing.so.4" | grep -q ' T ZXing_ReadBarcodes$'
			readelf -d "$ROOT/usr/lib/libZXing.so.4" | grep -q 'libzint\.so'
		]],
		dev = [[
			test -f "$ROOT/usr/include/ZXing/ReadBarcode.h"
			grep -q '^#define ZXING_USE_ZINT' "$ROOT/usr/include/ZXing/Version.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion zxing)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
