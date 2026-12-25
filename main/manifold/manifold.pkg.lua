local version = ZOI.VERSION or "3.5.5"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release's source tarball; the hash is the one in Arch Linux's
-- PKGBUILD. Upstream signs nothing.
local sha256 =
	"5b5bb677e819a73a7b4ac96bbf95d35120b2fc324bb22446a6b717a30bca82c0"

-- Manifold, reliable booleans of triangle meshes, as Arch Linux builds it
-- (with oneTBB), but only the library for 3D meshes: the 2D part needs
-- Clipper2, which is not packaged, and nothing packaged uses the Python
-- bindings. It stays at 3.x while Blender (@main/blender), its user, does
-- not build with 4.0.
--   main: the library
--   dev:  the headers, the .so link, the CMake package and the pkg-config
--         file

metadata({
	name = "manifold",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Geometry library for topological robustness",
	website = "https://github.com/elalish/manifold",
	git = "https://github.com/elalish/manifold",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Manifold authors",
		website = "https://github.com/elalish/manifold",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libmanifold.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
				libs = { "libmanifold.so.3" },
				hints = { dnf = "manifold", pacman = "manifold", apt = "libmanifold3" },
		},
	},
	tags = { "c++", "library", "geometry" },
	sources = {
		{
			url = "https://github.com/elalish/manifold/releases/download/v"
				.. version
				.. "/manifold-"
				.. version
				.. ".tar.gz",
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
					"zoi:@core/gzip",
					"zoi:@core/ninja",
					"zoi:@core/tar",
					"zoi:@main/onetbb:dev",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/pkgconf",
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
					"zoi:@main/manifold",
					"zoi:@main/onetbb:dev",
				},
			},
		},
	},
})

local src = "manifold-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libmanifold.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_SKIP_INSTALL_RPATH=ON",
			"-DMANIFOLD_CBIND=OFF",
			"-DMANIFOLD_CROSS_SECTION=OFF",
			"-DMANIFOLD_DOWNLOADS=OFF",
			"-DMANIFOLD_PAR=ON",
			"-DMANIFOLD_PYBIND=OFF",
			"-DMANIFOLD_TEST=OFF",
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

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			readelf -d "$ROOT/usr/lib/libmanifold.so.3" | grep -q 'SONAME.*libmanifold\.so\.3'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/manifold/manifold.h"
			test -f "$ROOT/usr/lib/cmake/manifold/manifoldConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion manifold)" = "$VER"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
