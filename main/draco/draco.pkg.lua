local version = ZOI.VERSION or "1.5.9"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash is the one in Arch Linux's
-- PKGBUILD. Upstream signs nothing.
local sha256 =
	"5b84e0e212ccc7b03ace681760a65a66fe2481a5f54df65154cfc8f0cbb87148"

-- Draco, compression of 3D meshes and point clouds, as Arch Linux builds
-- it. Blender's glTF import and export use it.
--   main: the library and the programs draco_encoder and draco_decoder
--   dev:  the headers, the .so link, the static library (which the CMake
--         package names), the CMake package and the pkg-config file

metadata({
	name = "draco",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Compression of 3D geometric meshes and point clouds",
	website = "https://google.github.io/draco/",
	git = "https://github.com/google/draco",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Google and the Draco authors",
		website = "https://google.github.io/draco/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "draco_decoder", "draco_encoder" },
		dev = {},
	},
	sub_provides = {
		main = { "libdraco.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
				commands = { "draco_encoder" },
				libs = { "libdraco.so.11" },
				hints = { dnf = "draco", pacman = "draco", apt = "draco" },
		},
	},
	tags = { "c++", "library", "cli", "graphics", "compression" },
	sources = {
		{
			url = "https://github.com/google/draco/archive/" .. version .. "/draco-" .. version .. ".tar.gz",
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
					"zoi:@core/python",
					"zoi:@core/tar",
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
					"zoi:@main/draco",
				},
			},
		},
	},
})

local src = "draco-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libdraco.a",
	"usr/lib/libdraco.so",
	"usr/lib/pkgconfig",
	"usr/share/cmake",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- Upstream's optimisation (-O3), as in Arch.
			"-DCMAKE_BUILD_TYPE=Release",
			"-DBUILD_SHARED_LIBS=ON",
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
		-- A triangle, compressed and unpacked with the staged programs.
		main = [[
			tmp="$(mktemp -d)"
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			printf 'v 0 0 0\nv 1 0 0\nv 0 1 0\nf 1 2 3\n' > "$tmp/in.obj"
			"$ROOT/usr/bin/draco_encoder" -i "$tmp/in.obj" -o "$tmp/mesh.drc"
			"$ROOT/usr/bin/draco_decoder" -i "$tmp/mesh.drc" -o "$tmp/out.obj"
			test "$(grep -c '^v ' "$tmp/out.obj")" = 3
			rm -r "$tmp"
			readelf -d "$ROOT/usr/lib/libdraco.so.11" | grep -q 'SONAME.*libdraco\.so\.11'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/draco/compression/encode.h"
			test -f "$ROOT/usr/share/cmake/draco/draco-config.cmake"
			test -L "$ROOT/usr/lib/libdraco.so"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
