local version = ZOI.VERSION or "0.7.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash is the one in Fedora's
-- sources file and Arch Linux's PKGBUILD. Upstream signs nothing.
local sha512 =
	"0aa86d28d4e611c873dd587911cf6ab74e3d6706194fbd7b8abe2587579eb590113ff82beb58386565ac72ef4fd5f7e3ec6b8d5a6b0dd3e2f8ec39cd1fa1a237"

-- Intel Open Path Guiding Library, which makes path tracers send their rays
-- where the light is, as Arch Linux builds it. Blender's Cycles uses it.
--   main: the library
--   dev:  the headers, the .so link and the CMake package

metadata({
	name = "openpgl",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Path guiding library for renderers",
	website = "https://www.openpgl.org/",
	git = "https://github.com/OpenPathGuidingLibrary/openpgl",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Intel Corporation",
		website = "https://www.openpgl.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libopenpgl.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
				libs = { "libopenpgl.so.0" },
				hints = { dnf = "openpgl", pacman = "openpgl", apt = "libopenpgl0" },
		},
	},
	tags = { "c++", "library", "graphics", "ray-tracing" },
	sources = {
		{
			url = "https://github.com/OpenPathGuidingLibrary/openpgl/archive/v" .. version .. "/openpgl-" .. version .. ".tar.gz",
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
					"zoi:@core/gzip",
					"zoi:@core/ninja",
					"zoi:@core/tar",
					"zoi:@main/onetbb:dev",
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
					"zoi:@main/onetbb",
				},
			},
			dev = {
				required = {
					"zoi:@main/onetbb:dev",
					"zoi:@main/openpgl",
				},
			},
		},
	},
})

local src = "openpgl-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libopenpgl.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- Upstream's optimisation (-O3), as in Arch.
			"-DCMAKE_BUILD_TYPE=Release",
			"-DOPENPGL_BUILD_STATIC=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE.txt")
	zlicense(src .. "/third-party-programs.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			readelf -d "$ROOT/usr/lib/libopenpgl.so.0" | grep -q 'SONAME.*libopenpgl\.so\.0'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/openpgl/openpgl.h"
			test -d "$ROOT/usr/lib/cmake/openpgl-$VER"
			test -L "$ROOT/usr/lib/libopenpgl.so"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
