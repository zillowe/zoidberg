local version = ZOI.VERSION or "3.2.3.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash is the one in Fedora's
-- sources file. Upstream signs its own tarball with Sigstore only.
local sha512 =
	"59c49f6cee3e11e481b4f33b058487539c5d79d65d84b91c1dc78d667cb5eb45411031a603d058549cfe67abef9d48f10ca8622b7ae14fb86821711d6996d268"

-- OpenImageIO, which reads and writes the image formats of film and 3D, as
-- Arch Linux builds it: with its programs, without the image viewer iv
-- (Qt), the Python bindings and the documentation. Open Shading Language,
-- OpenUSD and Blender use it.
--   main: the libraries and the programs (oiiotool, iinfo, maketx, ...)
--   dev:  the headers, the .so links, the CMake package and the pkg-config
--         file

metadata({
	name = "openimageio",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-xlarge-amd64",
			linux = "saas-linux-xlarge-amd64",
		},
		timeout = "2h",
	},
	description = "Library and tools for reading and writing images",
	website = "https://openimageio.org/",
	git = "https://github.com/AcademySoftwareFoundation/OpenImageIO",
	license = "Apache-2.0 AND BSD-3-Clause AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The OpenImageIO project",
		website = "https://openimageio.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "iconvert", "idiff", "igrep", "iinfo", "maketx", "oiiotool" },
		dev = {},
	},
	sub_provides = {
		main = { "libOpenImageIO.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
				commands = { "oiiotool" },
				libs = { "libOpenImageIO.so.3.2" },
				hints = { dnf = "OpenImageIO-utils", pacman = "openimageio", apt = "openimageio-tools" },
		},
	},
	tags = { "c++", "library", "cli", "graphics", "image" },
	sources = {
		{
			url = "https://github.com/AcademySoftwareFoundation/OpenImageIO/archive/v" .. version .. "/OpenImageIO-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/cmake",
					"zoi:@core/fmt",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/giflib:dev",
					"zoi:@core/gzip",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libjxl:dev",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libwebp:dev",
					"zoi:@core/ninja",
					"zoi:@core/openjpeg2:dev",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/tar",
					"zoi:@core/zlib",
					"zoi:@main/imath:dev",
					"zoi:@main/libheif:dev",
					"zoi:@main/libraw:dev",
					"zoi:@main/opencolorio:dev",
					"zoi:@main/openexr:dev",
					"zoi:@main/openjph:dev",
					"zoi:@main/pugixml:dev",
					"zoi:@main/robin-map",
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
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/giflib",
					"zoi:@core/glibc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libjxl",
					"zoi:@core/libpng",
					"zoi:@core/libtiff",
					"zoi:@core/libwebp",
					"zoi:@core/openjpeg2",
					"zoi:@core/zlib",
					"zoi:@main/imath",
					"zoi:@main/libheif",
					"zoi:@main/libraw",
					"zoi:@main/opencolorio",
					"zoi:@main/openexr",
					"zoi:@main/openjph",
					"zoi:@main/pugixml",
				},
			},
			dev = {
				required = {
					"zoi:@core/fmt",
					"zoi:@main/imath:dev",
					"zoi:@main/openexr:dev",
					"zoi:@main/openimageio",
				},
			},
		},
	},
})

local src = "OpenImageIO-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libOpenImageIO.so",
	"usr/lib/libOpenImageIO_Util.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_DOCS=OFF",
			"-DCMAKE_SKIP_INSTALL_RPATH=ON",
			"-DINSTALL_DOCS=OFF",
			"-DINSTALL_FONTS=OFF",
			"-DOIIO_BUILD_TESTS=OFF",
			-- The headers use the packaged fmt, not a copy of it.
			"-DOIIO_INTERNALIZE_FMT=OFF",
			"-DSTOP_ON_WARNING=OFF",
			"-DUSE_EXTERNAL_PUGIXML=ON",
			"-DUSE_PYTHON=OFF",
			"-DUSE_QT=OFF",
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

	zlicense(src .. "/LICENSE.md")
	zlicense(src .. "/THIRD-PARTY.md")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- An image, made, converted and read back with the staged programs.
		main = [[
			tmp="$(mktemp -d)"
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/oiiotool" --pattern constant:color=1,0.5,0 16x8 3 -d half -o "$tmp/a.exr"
			for format in png tif jpg webp; do
				"$ROOT/usr/bin/oiiotool" "$tmp/a.exr" -d uint8 -o "$tmp/a.$format"
				"$ROOT/usr/bin/iinfo" "$tmp/a.$format" | grep -q '16 x *8, 3 channel'
			done
			rm -r "$tmp"
			unset LD_LIBRARY_PATH
			readelf -d "$ROOT/usr/lib/libOpenImageIO.so.3.2" | grep -q 'SONAME.*libOpenImageIO\.so\.3\.2'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/OpenImageIO/imageio.h"
			test -f "$ROOT/usr/lib/cmake/OpenImageIO/OpenImageIOConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion OpenImageIO)" = "$VER"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
