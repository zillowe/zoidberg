local version = ZOI.VERSION or "8.0.2"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash is the one in Fedora's
-- sources file. Upstream signs nothing.
local sha512 =
	"5ca8fbac7bb9e7213b66c06be86939d29196e5f0ba272b385b3afbb3501a33127f56e900881c5e38d27af8119765b56fa42ff8ede20fe09957d06c9c2e402274"

-- Qhull, convex hulls and Delaunay triangulations, as Arch Linux builds it
-- (which calls this release 2020.2, upstream's name for 8.0.2), without the
-- static libraries and the deprecated non-reentrant library. Matplotlib
-- (@main/python/matplotlib) uses it.
--   main: the library and the programs (qconvex, qdelaunay, rbox, ...)
--   dev:  the headers, the .so link, the CMake package and the pkg-config
--         file

metadata({
	name = "qhull",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Convex hulls, Delaunay triangulations and Voronoi diagrams",
	website = "http://www.qhull.org/",
	git = "https://github.com/qhull/qhull",
	-- Qhull's own licence (COPYING.txt).
	license = "Qhull",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "C. Bradford Barber and The Geometry Center",
		website = "http://www.qhull.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "qconvex", "qdelaunay", "qhalf", "qhull", "qvoronoi", "rbox" },
		dev = {},
	},
	sub_provides = {
		main = { "libqhull_r.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
				commands = { "qhull" },
				libs = { "libqhull_r.so.8.0" },
				hints = { dnf = "qhull", pacman = "qhull", apt = "qhull-bin" },
		},
	},
	tags = { "c", "library", "cli", "geometry" },
	sources = {
		{
			url = "https://github.com/qhull/qhull/archive/v" .. version .. "/qhull-" .. version .. ".tar.gz",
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
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/qhull",
				},
			},
		},
	},
})

local src = "qhull-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libqhull_r.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_STATIC_LIBS=OFF",
			"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
			"-DCMAKE_SKIP_RPATH=ON",
			"-DLINK_APPS_SHARED=ON",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	-- pkg-config files of the static libraries, which are not built.
	files.remove({ "usr/lib/pkgconfig/qhullcpp.pc", "usr/lib/pkgconfig/qhullstatic*.pc" })
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged programs: the hull of a cube has 8 corners.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/rbox" c | "$ROOT/usr/bin/qconvex" s > hull.txt 2>&1
			grep -q 'Number of vertices: 8' hull.txt
			readelf -d "$ROOT/usr/lib/libqhull_r.so.8.0" | grep -q 'SONAME.*libqhull_r\.so\.8\.0'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libqhull_r/libqhull_r.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion qhull_r)" = "$VER"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
