local version = ZOI.VERSION or "4.0.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (SHA512). Arch Linux builds the git tag. Upstream signs nothing.
local sha512 =
	"463899514ef6c4b6421e5eb1da390503b6024ffabd3535947eceda16ddbede7718542ff46e6213b65503f1bdb3bbccaa3d4ad99805698ce9a16036b00157b3c1"

-- OpenSlide, the C library for whole-slide (virtual slide) microscopy
-- images, as Arch Linux builds it: Meson with cairo, OpenJPEG, libtiff,
-- libjpeg, libpng, libxml2, SQLite, zstd, GLib and main/libdicom (DICOM
-- slides), the tools, upstream's test suite left out (-Dtest=disabled, as
-- Arch Linux), and the Doxygen API reference installed as Arch Linux does.
-- libvips and timg read slides with it.
--   main: libopenslide.so.1, slidetool and the openslide-* tools
--   dev:  the headers, .so link and pkg-config file
--   docs: the API reference (Doxygen HTML)

metadata({
	name = "openslide",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C library for reading virtual slide images",
	website = "https://openslide.org/",
	git = "https://github.com/openslide/openslide",
	license = "LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Carnegie Mellon University and the OpenSlide contributors",
		website = "https://openslide.org/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "slidetool", "openslide-quickhash1sum", "openslide-show-properties", "openslide-write-png" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libopenslide.so" },
		dev = {},
		docs = {},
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
			libs = { "libopenslide.so.1" },
			hints = { dnf = "openslide", pacman = "openslide", apt = "libopenslide1" },
		},
	},
	tags = { "c", "library", "image", "medical", "microscopy" },
	sources = {
		{
			url = "https://github.com/openslide/openslide/releases/download/v"
				.. version
				.. "/openslide-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/glib2:devel",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/openjpeg2:dev",
					"zoi:@core/pkgconf",
					"zoi:@core/sqlite",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					"zoi:@main/cairo:dev",
					"zoi:@main/libdicom:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff",
					"zoi:@core/libxml2",
					"zoi:@core/openjpeg2",
					"zoi:@core/sqlite",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					"zoi:@main/cairo",
					"zoi:@main/libdicom",
				},
			},
			dev = {
				required = {
					"zoi:@main/openslide",
					-- Its .pc files require these.
					"zoi:@core/libtiff:dev",
					"zoi:@core/openjpeg2:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/libdicom:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "openslide-" .. version
local dev_files = { "usr/include", "usr/lib/libopenslide.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dtest=disabled", "-Ddoc=enabled" })
		meson.compile("build")
		sh.run([[ninja -C build doc/html]])
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	sh.run([[
		install -d "$ROOT/usr/share/doc/openslide"
		cp -r build/doc/html "$ROOT/usr/share/doc/openslide"
	]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/share/doc" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/doc" })
	end

	zlicense(src .. "/COPYING.LESSER")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's test suite needs slide images downloaded at test time
		-- (Arch Linux leaves it out too): the staged library links its
		-- format libraries and the tools report the version.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			for n in libdicom libopenjp2 libtiff libcairo libsqlite3 libzstd; do
				readelf -d "$ROOT/usr/lib/libopenslide.so.1" | grep -q "NEEDED.*$n"
			done
			"$ROOT/usr/bin/slidetool" --version 2>&1 | grep -q "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/openslide/openslide.h"
			grep -q "^Version: $VER" "$ROOT/usr/lib/pkgconfig/openslide.pc"
		]],
		docs = [[
			test -f "$ROOT/usr/share/doc/openslide/html/index.html"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
