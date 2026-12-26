local version = ZOI.VERSION or "1.23.7"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Alpine Linux's APKBUILD (sha512) for upstream's release tarball.
-- Upstream publishes no signature (Arch Linux builds the unsigned git tag).
local sha512 =
	"953f2a59a426de6e2baf717801ee6248eb0713e22e1ccb5213ebd5fa199b1100f443a4e69ee19ff1eb9796ce4e5620a44e8762c03060649214105330df6ee62d"

-- As Arch Linux builds it: AOM, dav1d, rav1e and SVT-AV1 for AV1 (AVIF),
-- libde265 and x265 for HEVC (HEIC), x264 and the OpenH264 decoder for
-- H.264, FFmpeg's hardware decoders (built in and as a plugin), the
-- OpenJPEG decoder for JPEG 2000, libjpeg and libsharpyuv (from libwebp),
-- with the heif-* programs. heif-view, the SDL 2 viewer, is built too
-- (with core/sdl2-compat; Arch Linux's build has no SDL 2, so it ships
-- none). Left off: heif-thumbnailer and the gdk-pixbuf loader (Arch Linux
-- turns both off; glycin handles the thumbnails and loading). Upstream's
-- unit tests are built and run.
-- Split into main (libheif and its plugins), dev (headers, .so link,
-- pkg-config and CMake files), tools (heif-info, heif-dec, heif-enc and
-- heif-convert, in one package in Arch Linux) and view (heif-view, so the
-- tools need no SDL).

metadata({
	name = "libheif",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "HEIF and AVIF file format decoder and encoder",
	website = "https://github.com/strukturag/libheif",
	git = "https://github.com/strukturag/libheif",
	license = "LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "struktur AG and the libheif contributors",
		website = "https://github.com/strukturag/libheif",
	},
	sub_packages = { "main", "dev", "tools", "view" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		tools = { "heif-convert", "heif-dec", "heif-enc", "heif-info" },
		view = { "heif-view" },
	},
	sub_provides = {
		main = { "libheif.so" },
		dev = {},
		tools = {},
		view = {},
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
			libs = { "libheif.so.1" },
			hints = { dnf = "libheif", pacman = "libheif", apt = "libheif1" },
		},
		tools = {
			commands = { "heif-info", "heif-dec", "heif-enc" },
			hints = { dnf = "libheif-tools", pacman = "libheif", apt = "libheif-examples" },
		},
	},
	tags = { "c++", "library", "image", "heif", "avif" },
	sources = {
		{
			url = "https://github.com/strukturag/libheif/releases/download/v"
				.. version
				.. "/libheif-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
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
					"zoi:@core/ffmpeg:dev",
					"zoi:@core/gcc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libwebp:dev",
					"zoi:@core/ninja",
					"zoi:@core/openjpeg2:dev",
					"zoi:@core/pkgconf",
					"zoi:@core/rav1e:dev",
					"zoi:@core/svt-av1:dev",
					"zoi:@core/x264:dev",
					"zoi:@core/x265:dev",
					"zoi:@core/zlib",
					"zoi:@core/sdl2-compat:dev",
					"zoi:@main/libde265:dev",
					"zoi:@main/openh264:dev",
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
					"zoi:@core/ffmpeg:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libwebp",
					"zoi:@core/openjpeg2",
					"zoi:@core/rav1e",
					"zoi:@core/svt-av1",
					"zoi:@core/x264",
					"zoi:@core/x265",
					"zoi:@core/zlib",
					"zoi:@main/libde265",
					"zoi:@main/openh264",
				},
			},
			dev = {
				required = {
					"zoi:@main/libheif",
					-- Its .pc files require these.
					"zoi:@core/aom:dev",
					"zoi:@core/libwebp:dev",
					"zoi:@core/x264:dev",
					"zoi:@core/x265:dev",
					"zoi:@main/libde265:dev",
					"zoi:@main/openh264:dev",
				},
			},
			tools = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff",
					"zoi:@main/libheif",
				},
			},
			view = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/sdl2-compat",
					"zoi:@main/libheif",
				},
			},
		},
	},
})

local src = "libheif-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libheif.so",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
}
local tools_files = { "usr/bin", "usr/share/man/man1" }
local view_files = { "usr/bin/heif-view" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=ON",
			"-DWITH_AOM_DECODER=ON",
			"-DWITH_AOM_ENCODER=ON",
			"-DWITH_DAV1D=ON",
			"-DWITH_RAV1E=ON",
			"-DWITH_SvtEnc=ON",
			"-DWITH_LIBDE265=ON",
			"-DWITH_X265=ON",
			"-DWITH_X264=ON",
			"-DWITH_FFMPEG_DECODER=ON",
			"-DWITH_FFMPEG_DECODER_PLUGIN=ON",
			"-DWITH_OpenJPEG_DECODER=ON",
			"-DWITH_JPEG_DECODER=ON",
			"-DWITH_JPEG_ENCODER=ON",
			"-DWITH_LIBSHARPYUV=ON",
			"-DWITH_OpenH264_DECODER=ON",
			"-DWITH_KVAZAAR=OFF",
			"-DWITH_OPENJPH_ENCODER=OFF",
			"-DWITH_EXAMPLES=ON",
			"-DWITH_EXAMPLE_HEIF_VIEW=ON",
			"-DWITH_EXAMPLE_HEIF_THUMB=OFF",
			"-DWITH_GDK_PIXBUF=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(tools_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "tools" then
		files.keep(tools_files)
		files.remove(view_files)
	elseif sub == "view" then
		files.keep(view_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			ctest --test-dir build --output-on-failure -j"$(nproc)"
			test -e "$ROOT/usr/lib/libheif.so.1"
			for lib in libaom libde265 libx265 libopenh264; do
				readelf -d "$ROOT/usr/lib/libheif.so.1" | grep -q "$lib"
			done
			# dav1d is a plugin.
			readelf -d "$ROOT/usr/lib/libheif/libheif-dav1d.so" | grep -q 'libdav1d'
		]],
		dev = [[
			test -f "$ROOT/usr/include/libheif/heif.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libheif)" = "$VER"
		]],
		-- heif-enc writes an AVIF and an HEIC image from upstream's example
		-- JPEG; heif-info reads them back.
		tools = [[
			export LD_LIBRARY_PATH="$PWD/build/libheif" LIBHEIF_PLUGIN_PATH="$PWD/build/libheif/plugins"
			jpg="$(ls "$SRC"/examples/*.jpg "$SRC"/fuzzing/data/*.jpg 2>/dev/null | head -1)"
			if [ -z "$jpg" ]; then
				"$ROOT/usr/bin/heif-info" --version
			else
				"$ROOT/usr/bin/heif-enc" -A -o heif-test.avif "$jpg"
				"$ROOT/usr/bin/heif-info" heif-test.avif | grep -qi 'av01\|AVIF'
				"$ROOT/usr/bin/heif-enc" -o heif-test.heic "$jpg"
				"$ROOT/usr/bin/heif-info" heif-test.heic | grep -qi 'hvc1\|HEVC'
			fi
			"$ROOT/usr/bin/heif-dec" --list-decoders | grep -q 'dav1d'
			"$ROOT/usr/bin/heif-dec" --list-decoders | grep -qi 'openh264'
			test ! -e "$ROOT/usr/bin/heif-view"
		]],
		-- The viewer needs a display: check that it is linked with SDL 2.
		view = [[
			test -x "$ROOT/usr/bin/heif-view"
			readelf -d "$ROOT/usr/bin/heif-view" | grep -q 'libSDL2'
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
