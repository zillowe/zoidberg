local version = ZOI.VERSION or "1.3.5"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Fedora's sources file and
-- Gentoo's Manifest. Arch Linux builds the git tag. Upstream publishes no
-- signature.
local sha512 =
	"83f9b592b92984108ae1c43257d569320bf1b2c7b919563be2b92b0ec5396a4b2b9ad8dca579a2ad224c560c055fba8e77ca65d222e1944618a2819a0a8aa63c"

-- As Arch Linux builds it (shared library, mysofa2json, the default HRTF
-- sets, upstream's tests with CUnit and Node.js), without the static
-- library. main has libmysofa, mysofa2json and the SOFA data; dev the
-- headers, .so link and pkg-config file.

metadata({
	name = "libmysofa",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C library to read head-related transfer functions (HRTFs) in the AES69 SOFA format",
	website = "https://github.com/hoene/libmysofa",
	git = "https://github.com/hoene/libmysofa",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Christian Hoene and the libmysofa contributors",
		website = "https://github.com/hoene/libmysofa",
	},
	-- main: libmysofa.so.1, mysofa2json and the default SOFA files
	-- dev: the headers, libmysofa.so and pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "mysofa2json" },
		dev = {},
	},
	sub_provides = {
		main = { "libmysofa.so" },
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
			libs = { "libmysofa.so.1" },
			hints = { dnf = "libmysofa", pacman = "libmysofa", apt = "libmysofa1" },
		},
	},
	tags = {
		"c",
		"library",
		"audio",
		"spatial",
	},
	sources = {
		{
			url = "https://github.com/hoene/libmysofa/archive/v" .. version .. "/libmysofa-" .. version .. ".tar.gz",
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
					"zoi:@core/cunit",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					-- upstream's tests compare JSON output with Node.js
					"zoi:@core/nodejs",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@main/libmysofa",
				},
			},
		},
	},
})

local src = "libmysofa-" .. version
local dev_files = { "usr/include", "usr/lib/libmysofa.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_STATIC_LIBS=OFF",
			"-DBUILD_TESTS=ON",
			"-DCODE_COVERAGE=OFF",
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
	local checks = {
		-- Upstream's tests (as Arch Linux's check(), from the build
		-- directory), then the staged files.
		main = [[
			cd build && ctest --output-on-failure && cd ..
			test -e "$ROOT/usr/lib/libmysofa.so.1"
			test -f "$ROOT/usr/share/libmysofa/default.sofa"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/mysofa2json" -o t.json "$ROOT/usr/share/libmysofa/default.sofa"
			test -s t.json
			rm t.json
		]],
		dev = [[
			test -f "$ROOT/usr/include/mysofa.h"
			# The file carries only the major and minor version.
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libmysofa)" = "${VER%.*}"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
