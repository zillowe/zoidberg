local version = ZOI.VERSION or "0.10"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Fedora's sources
-- file (SHA512), and Arch Linux pins the same archive (sha256 7700eced...).
-- Upstream signs nothing.
local sha512 =
	"e561ae14711d740a966255a2d0a392864181829f8fc24891d337b8fd892368e0c34f2be617a5437b034cc42474ad770f63774d4e27640fa43f794b9d03f660fc"

-- As Arch Linux builds it: a shared library on the system gumbo-parser.
-- Upstream's tests stay off (as Arch Linux): since 0.10 they live in a
-- separate repository (litehtml-tests, with its reference renderings) that
-- LITEHTML_BUILD_TESTING clones at configure time as an ExternalProject,
-- so @core/gtest alone does not enable them. Qt Assistant (@main/kde/qt6-tools) renders help pages
-- with it.
--   main: liblitehtml
--   dev:  the headers, .so link and CMake files

metadata({
	name = "litehtml",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Fast and lightweight HTML/CSS rendering engine",
	website = "http://www.litehtml.com/",
	git = "https://github.com/litehtml/litehtml",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Yuri Kobets and the litehtml contributors",
		website = "http://www.litehtml.com/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "liblitehtml.so" },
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
			libs = { "liblitehtml.so.0" },
			hints = { dnf = "litehtml", pacman = "litehtml" },
		},
	},
	tags = { "c++", "library", "html", "css", "rendering" },
	sources = {
		{
			url = "https://github.com/litehtml/litehtml/archive/v" .. version .. "/litehtml-" .. version .. ".tar.gz",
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
					"zoi:@core/pkgconf",
					"zoi:@main/gumbo-parser:dev",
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
					"zoi:@main/gumbo-parser",
				},
			},
			dev = {
				required = {
					"zoi:@main/gumbo-parser:dev",
					"zoi:@main/litehtml",
				},
			},
		},
	},
})

local src = "litehtml-" .. version
local dev_files = { "usr/include", "usr/lib/liblitehtml.so", "usr/lib/cmake" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DEXTERNAL_GUMBO=ON",
			"-DBUILD_SHARED_LIBS=ON",
			"-DLITEHTML_BUILD_TESTING=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	-- The CMake package looks for a gumbo CMake package that gumbo-parser
	-- does not install (as Arch Linux, drop that lookup).
	sh.run([[sed -e '/gumbo/d' -i "$ROOT/usr/lib/cmake/litehtml/litehtmlConfig.cmake"]])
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
		-- The staged library links the system gumbo.
		main = [[
			test -e "$ROOT/usr/lib/liblitehtml.so.0"
			readelf -d "$ROOT/usr/lib/liblitehtml.so.0" | grep -q 'libgumbo\.so'
		]],
		dev = [[
			test -f "$ROOT/usr/include/litehtml/litehtml.h"
			test -f "$ROOT/usr/lib/cmake/litehtml/litehtmlConfig.cmake"
			! grep -q gumbo "$ROOT/usr/lib/cmake/litehtml/litehtmlConfig.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
