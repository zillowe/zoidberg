local version = ZOI.VERSION or "11.0.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Gentoo's Manifest
-- (SHA512) and FreeBSD's distinfo (SHA256). Arch Linux builds the same
-- release from the git tag. Upstream signs nothing.
local sha512 =
	"8a6ddd48c96bc4287437d5b5ca62c131c4416c57310b664c9088ca9c1ac9f4d43d16c1bad03f82dc5588d9486752f510d631609a3930f1d4243f12184ad1c5f9"
local sha256 = "5556deb5081fb246ee92afae73efd943c889cef0cafea92b0b82422d6a18f289"

-- TinyXML-2, a small C++ XML parser, as Arch Linux builds it: shared, with
-- upstream's tests run in test() (as Arch Linux's check()). EncFS
-- (@main/encfs) reads its configuration with it.
--   main: the library
--   dev:  the header, the .so link, the CMake package and pkg-config file

metadata({
	name = "tinyxml2",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Simple XML parser made for easy integration",
	website = "https://github.com/leethomason/tinyxml2",
	git = "https://github.com/leethomason/tinyxml2",
	license = "Zlib",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Lee Thomason",
		website = "https://github.com/leethomason/tinyxml2",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libtinyxml2.so" },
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
			libs = { "libtinyxml2.so.11" },
			hints = { dnf = "tinyxml2", pacman = "tinyxml2", apt = "libtinyxml2-11" },
		},
	},
	tags = { "c++", "library", "xml", "parser" },
	sources = {
		{
			url = "https://github.com/leethomason/tinyxml2/archive/" .. version .. "/tinyxml2-" .. version .. ".tar.gz",
			sha512 = sha512,
			sha256 = sha256,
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
					"zoi:@main/tinyxml2",
				},
			},
		},
	},
})

local src = "tinyxml2-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libtinyxml2.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-Dtinyxml2_SHARED_LIBS=ON" })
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

	zlicense(src .. "/LICENSE.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- library's soname.
		main = [[
			ctest --test-dir build --output-on-failure
			readelf -d "$ROOT/usr/lib/libtinyxml2.so.$VER" | grep -q 'SONAME.*libtinyxml2\.so\.11'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/tinyxml2.h"
			test -L "$ROOT/usr/lib/libtinyxml2.so"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion tinyxml2)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/tinyxml2/tinyxml2-config.cmake"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
