local version = ZOI.VERSION or "1.6.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.6.0 tag (upstream publishes no tarball of its
-- own); the hash matches Alpine Linux's APKBUILD (sha512) and Gentoo's
-- Manifest. Upstream does not sign it. (Arch Linux builds the tag from git.)
local sha512 =
	"7567aaa78219cc490a6f76210fba1f130f0c17aeaa06432ab1207e0fd03404abe31042e8b03971aa0d04ad65d39469f13575fe0072fb920c38581d39568b70fb"

-- Recast (navigation mesh construction) and Detour (path finding), with
-- DetourCrowd, DetourTileCache and DebugUtils: the routing engine of
-- @main/kde/kosmindoormap. Built as Arch Linux builds it (shared
-- libraries), except:
--   - RecastDemo is not built (-DRECASTNAVIGATION_DEMO=OFF, as Alpine
--     Linux): an SDL2/OpenGL developer demo that installs its meshes, test
--     cases and a font into /usr/bin. The examples are left out too.
--   - Upstream's tests are built and run in test(), against the system
--     Catch2 (@main/catch2): the amalgamated copy in Tests/Contrib is
--     deleted in prepare().
-- CMAKE_POLICY_VERSION_MINIMUM=3.5 as Arch: the build declares CMake 3.1,
-- which CMake 4 refuses.
--   main: the five shared libraries
--   dev:  headers, .so links, the pkg-config file and the CMake package

metadata({
	name = "recastnavigation",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Navigation-mesh construction and path finding toolset for games",
	website = "https://recastnav.com/",
	git = "https://github.com/recastnavigation/recastnavigation",
	license = "Zlib",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mikko Mononen and the Recast Navigation contributors",
		website = "https://github.com/recastnavigation/recastnavigation",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = {
			"libDebugUtils.so",
			"libDetour.so",
			"libDetourCrowd.so",
			"libDetourTileCache.so",
			"libRecast.so",
		},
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
			libs = { "libDetour.so.1", "libRecast.so.1" },
			hints = { dnf = "recastnavigation", pacman = "recastnavigation" },
		},
	},
	tags = { "c++", "library", "navigation", "pathfinding", "game" },
	sources = {
		{
			url = "https://github.com/recastnavigation/recastnavigation/archive/refs/tags/v"
				.. version
				.. ".tar.gz",
			name = "recastnavigation-" .. version .. ".tar.gz",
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
					-- Upstream's tests.
					"zoi:@main/catch2",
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
					"zoi:@main/recastnavigation",
				},
			},
		},
	},
})

local src = "recastnavigation-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
	"usr/lib/libDebugUtils.so",
	"usr/lib/libDetour.so",
	"usr/lib/libDetourCrowd.so",
	"usr/lib/libDetourTileCache.so",
	"usr/lib/libRecast.so",
}

function prepare()
	once.run("prepared", function()
		sh.run([[rm -r "$SRC/Tests/Contrib/catch2"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_SHARED_LIBS=ON",
			"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
			"-DRECASTNAVIGATION_DEMO=OFF",
			"-DRECASTNAVIGATION_EXAMPLES=OFF",
			"-DRECASTNAVIGATION_TESTS=ON",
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

	zlicense(src .. "/License.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Recast and Detour), as Alpine Linux runs them;
		-- then the staged libraries.
		main = [[
			ctest --test-dir build --output-on-failure -j"$(nproc)"
			for l in DebugUtils Detour DetourCrowd DetourTileCache Recast; do
				test -e "$ROOT/usr/lib/lib$l.so.1"
			done
			test ! -e "$ROOT/usr/bin"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion recastnavigation)" = "$VER"
			test -f "$ROOT/usr/include/recastnavigation/Recast.h"
			test -f "$ROOT/usr/include/recastnavigation/DetourNavMeshQuery.h"
			test -f "$ROOT/usr/lib/cmake/recastnavigation/recastnavigation-config.cmake"
			test -L "$ROOT/usr/lib/libRecast.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
