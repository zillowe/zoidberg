local version = ZOI.VERSION or "1.6.3"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- OSGeo's release tarball; the hash matches Fedora's sources file
-- (SHA512). Upstream does not sign releases.
local sha512 =
	"9cb5625f6b94ca2f48c222b5adaee0d9955b70f621c51bc54a47e922e9b6ac547bc3efaf67df56ecb3829d9313d57c85afa46cf00a7e03f779c694407e371943"

-- Shapelib, the C library and tools for ESRI Shapefiles and their dBase
-- tables (Marble's shapefile plugin uses it), as Arch Linux builds it
-- (configure, no static library), with upstream's tests.
--   main: the library and the command-line tools
--   dev:  the header, the .so link and the pkg-config file

metadata({
	name = "shapelib",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Simple C API for reading and writing ESRI Shapefiles",
	website = "http://shapelib.maptools.org/",
	git = "https://github.com/OSGeo/shapelib",
	license = "MIT OR LGPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Frank Warmerdam and the Shapelib contributors",
		website = "http://shapelib.maptools.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"Shape_PointInPoly",
			"csv2shp",
			"dbfadd",
			"dbfcat",
			"dbfcreate",
			"dbfdump",
			"dbfinfo",
			"shpadd",
			"shpcat",
			"shpcentrd",
			"shpcreate",
			"shpdata",
			"shpdump",
			"shpdxf",
			"shpfix",
			"shpinfo",
			"shprewind",
			"shpsort",
			"shptreedump",
			"shputils",
			"shpwkb",
		},
		dev = {},
	},
	sub_provides = {
		main = { "libshp.so" },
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
			libs = { "libshp.so.4" },
			hints = { dnf = "shapelib", pacman = "shapelib", apt = "libshp4" },
		},
	},
	tags = { "c", "library", "gis", "shapefile" },
	sources = {
		{
			url = "https://download.osgeo.org/shapelib/shapelib-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/shapelib",
				},
			},
		},
	},
})

local src = "shapelib-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/pkgconfig",
	"usr/lib/libshp.so",
}

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE-MIT")
	zlicense(src .. "/LICENSE-LGPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, then a shapefile written and read back with
		-- the staged tools.
		main = [[
			make -C "$SRC" check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libshp.so.4"
			"$ROOT/usr/bin/shpcreate" t point
			"$ROOT/usr/bin/shpadd" t 1 2
			"$ROOT/usr/bin/shpdump" t | grep -q 'Shapefile Type: Point'
			rm -f t.shp t.shx
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/shapefil.h"
			test -L "$ROOT/usr/lib/libshp.so"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion shapelib)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
