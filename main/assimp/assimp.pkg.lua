local version = ZOI.VERSION or "6.0.6"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, pinned by Arch Linux's sha512sums.
-- Upstream signs nothing.
local sha512 =
	"58c34e74721feb4cd2951c317ec08653e574d1d9fd9551c2752f0733482b602e51b27da379d3ff3a596eba77a6366efb02e6d98cc3f244faa946b7634acaff60"

-- As Arch Linux builds it (Release, the assimp command, the system zlib,
-- no samples, warnings not fatal). The unit tests (upstream's bundled
-- GoogleTest) are not built, as Arch Linux does not run them; the staged
-- command reads upstream's test models instead. Qt Quick 3D
-- (@main/kde/qt6-quick3d) imports 3D assets with it.
--   main: libassimp and assimp
--   dev:  the headers, .so link, pkg-config and CMake files

metadata({
	name = "assimp",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library to import various well-known 3D model formats in an uniform manner",
	website = "https://www.assimp.org/",
	git = "https://github.com/assimp/assimp",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kim Kulling and the assimp team",
		website = "https://www.assimp.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "assimp" },
		dev = {},
	},
	sub_provides = {
		main = { "libassimp.so" },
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
			libs = { "libassimp.so.6" },
			commands = { "assimp" },
			hints = { dnf = "assimp", pacman = "assimp", apt = "assimp-utils" },
		},
	},
	tags = { "c++", "library", "3d", "graphics", "import" },
	sources = {
		{
			url = "https://github.com/assimp/assimp/archive/v" .. version .. ".tar.gz",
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
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@main/assimp",
				},
			},
		},
	},
})

local src = "assimp-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libassimp.so",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_BUILD_TYPE=Release",
			"-DASSIMP_BUILD_SAMPLES=OFF",
			"-DASSIMP_WARNINGS_AS_ERRORS=OFF",
			"-DASSIMP_BUILD_ASSIMP_TOOLS=ON",
			"-DASSIMP_BUILD_ZLIB=OFF",
			"-DASSIMP_BUILD_TESTS=OFF",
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
		-- The staged command reads two of upstream's test models.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/assimp" version | grep -q 'Version 6\.'
			"$ROOT/usr/bin/assimp" info "$SRC/test/models/OBJ/box.obj" | grep -q 'Meshes'
			"$ROOT/usr/bin/assimp" info "$SRC/test/models/PLY/cube.ply" | grep -q 'Meshes'
		]],
		dev = [[
			test -f "$ROOT/usr/include/assimp/Importer.hpp"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion assimp)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/assimp-6.0/assimpConfig.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
