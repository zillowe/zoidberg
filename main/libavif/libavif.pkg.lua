local version = ZOI.VERSION or "1.4.2"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream publishes no signed source tarball; these are GitHub's archives
-- of the v1.4.2 tag and of the libargparse commit its programs build with
-- (cmake/Modules/LocalLibargparse.cmake), pinned by hash. Both hashes match
-- Alpine Linux's APKBUILD (sha512).
local sha512 =
	"cbf31827884058acc54d3b1fa0f2059f022691609a76e0f913981d5b8c1be60f52069a25b61c888c09e963161d1f4c9bf692c0716ab0ee067a4ccaa4e36d9ce1"
local libargparse_commit = "ee74d1b53bd680748af14e737378de57e2a0a954"
local libargparse_sha512 =
	"6d6e47f4c1a63f085a90bc4d9f6dca7462f5e72d2a4a3b7a6d6df54632edbd4a9deb8f9b8c08517031b0c9ca89e0a1b48bb35261b3e660e4601e28a39f8e7ef1"

-- As Arch Linux builds it: the AOM, dav1d, rav1e and SVT-AV1 codecs,
-- libsharpyuv (from libwebp), libxml2 (gain maps) and the avifenc, avifdec
-- and avifgainmaputil programs, and libyuv (@main/libyuv) for fast scaling
-- and conversion; the gdk-pixbuf loader off, as Arch Linux (glycin loads
-- AVIF), and the programs' manual pages (rendered with @main/pandoc).
-- Upstream's C tests are built and run (not the GoogleTest ones).
-- Split into main (libavif), dev (headers, .so link, pkg-config and CMake
-- files) and tools (the programs and their manual pages, in one package in
-- Arch Linux).

metadata({
	name = "libavif",
	repo = "main",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Library for encoding and decoding AVIF files",
	website = "https://github.com/AOMediaCodec/libavif",
	git = "https://github.com/AOMediaCodec/libavif",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alliance for Open Media and the libavif contributors",
		website = "https://github.com/AOMediaCodec/libavif",
	},
	sub_packages = { "main", "dev", "tools" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		tools = { "avifdec", "avifenc", "avifgainmaputil" },
	},
	sub_provides = {
		main = { "libavif.so" },
		dev = {},
		tools = {},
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
			libs = { "libavif.so.16" },
			hints = { dnf = "libavif", pacman = "libavif", apt = "libavif16" },
		},
		tools = {
			commands = { "avifenc", "avifdec" },
			hints = { dnf = "libavif-tools", pacman = "libavif", apt = "libavif-bin" },
		},
	},
	tags = { "c", "library", "image", "avif", "av1" },
	sources = {
		{
			url = "https://github.com/AOMediaCodec/libavif/archive/v" .. version .. "/libavif-v" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://github.com/kmurray/libargparse/archive/" .. libargparse_commit .. ".tar.gz",
			sha512 = libargparse_sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/aom:dev",
					"zoi:@core/cmake",
					"zoi:@core/dav1d:dev",
					"zoi:@core/gcc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libwebp:dev",
					"zoi:@core/libxml2",
					"zoi:@core/nasm",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/rav1e:dev",
					"zoi:@core/svt-av1:dev",
					"zoi:@core/zlib",
					"zoi:@main/libyuv",
					-- The manual pages.
					"zoi:@main/pandoc",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/aom",
					"zoi:@core/dav1d",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/libwebp",
					"zoi:@core/libxml2",
					"zoi:@core/rav1e",
					"zoi:@core/svt-av1",
					"zoi:@main/libyuv",
				},
			},
			dev = {
				required = {
					"zoi:@main/libavif",
					-- Its .pc files require these.
					"zoi:@core/aom:dev",
					"zoi:@core/dav1d:dev",
					"zoi:@core/libwebp:dev",
					"zoi:@core/rav1e:dev",
					"zoi:@core/svt-av1:dev",
				},
			},
			tools = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/zlib",
					"zoi:@main/libavif",
				},
			},
		},
	},
})

local src = "libavif-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libavif.so",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
}

function prepare()
	once.run("prepared", function()
		-- Where upstream's LocalLibargparse.cmake looks for it (Arch
		-- Linux's prepare()).
		sh.run(
			[[
			rm -rf "$SRC/ext/libargparse"
			cp -r "libargparse-$COMMIT" "$SRC/ext/libargparse"
		]],
			{ SRC = src, COMMIT = libargparse_commit }
		)
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DAVIF_BUILD_APPS=ON",
			"-DAVIF_BUILD_MAN_PAGES=ON",
			"-DAVIF_BUILD_TESTS=ON",
			"-DAVIF_GTEST=OFF",
			"-DAVIF_CODEC_AOM=SYSTEM",
			"-DAVIF_CODEC_DAV1D=SYSTEM",
			"-DAVIF_CODEC_RAV1E=SYSTEM",
			"-DAVIF_CODEC_SVT=SYSTEM",
			"-DAVIF_LIBSHARPYUV=SYSTEM",
			"-DAVIF_LIBXML2=SYSTEM",
			"-DAVIF_LIBYUV=SYSTEM",
			"-DAVIF_BUILD_GDK_PIXBUF=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/bin", "usr/share/man" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "tools" then
		files.keep({ "usr/bin", "usr/share/man" })
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			ctest --test-dir build --output-on-failure -j"$(nproc)"
			test -e "$ROOT/usr/lib/libavif.so.16"
			for lib in libaom libdav1d librav1e libSvtAv1Enc libsharpyuv libyuv; do
				readelf -d "$ROOT/usr/lib/libavif.so.16" | grep -q "$lib"
			done
		]],
		dev = [[
			test -f "$ROOT/usr/include/avif/avif.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libavif)" = "$VER"
		]],
		-- avifenc encodes one of upstream's test images with each encoder;
		-- avifdec decodes the results back to PNG.
		tools = [[
			export LD_LIBRARY_PATH="$PWD/build"
			img="$SRC/tests/data/paris_exif_xmp_icc.jpg"
			[ -f "$img" ] || img="$(ls "$SRC"/tests/data/*.png | head -1)"
			# SVT-AV1 encodes 4:2:0 only.
			for codec in aom rav1e svt; do
				"$ROOT/usr/bin/avifenc" -c "$codec" -y 420 -s 10 "$img" "avif-test-$codec.avif"
				"$ROOT/usr/bin/avifdec" -c dav1d "avif-test-$codec.avif" "avif-test-$codec.png"
				head -c 8 "avif-test-$codec.png" | grep -q 'PNG'
			done
			test -f "$ROOT/usr/share/man/man1/avifenc.1"
			test -f "$ROOT/usr/share/man/man1/avifdec.1"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
