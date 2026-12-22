local version = ZOI.VERSION or "1.6.0"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512), which pins the same
-- release tarball; upstream's detached signature is not checked here.
local sha512 =
	"5c159d9760efcb92749092536daada22c0a73c20926c76097a5f0448ddbf874cf761324ca97925ca5f578b30477564b2b072b47667e504673797128b31cafcbf"

-- As Arch Linux builds it (CMake, shared, NDEBUG; cwebp, dwebp, gif2webp,
-- img2webp, webpinfo and webpmux; no vwebp, which needs OpenGL/GLUT), with
-- upstream's tests, split as Arch Linux splits it:
--   main:  libwebp, libwebpdecoder, libwebpdemux, libwebpmux, libsharpyuv
--   dev:   the headers, .so links, pkg-config and CMake files
--   utils: the tools and their manual pages
-- Differences: TIFF input for cwebp is off, because core/libtiff links
-- libwebp (building against it would make the two build-depend on each
-- other); Arch Linux's patch that also installs anim_diff and anim_dump is
-- not applied.
-- core/ffmpeg (--enable-libwebp), core/libtiff and core/libjxl link it.

metadata({
	name = "libwebp",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "WebP image format library",
	website = "https://developers.google.com/speed/webp/",
	git = "https://chromium.googlesource.com/webm/libwebp",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Google and the WebM Project authors",
		website = "https://developers.google.com/speed/webp/",
	},
	sub_packages = { "main", "dev", "utils" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		utils = { "cwebp", "dwebp", "gif2webp", "img2webp", "webpinfo", "webpmux" },
	},
	sub_provides = {
		main = {
			"libsharpyuv.so",
			"libwebp.so",
			"libwebpdecoder.so",
			"libwebpdemux.so",
			"libwebpmux.so",
		},
		dev = {},
		utils = {},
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
			libs = { "libwebp.so.7", "libwebpdemux.so.2", "libwebpmux.so.3", "libsharpyuv.so.0" },
			hints = { dnf = "libwebp", pacman = "libwebp", apt = "libwebp7" },
		},
		utils = {
			commands = { "cwebp", "dwebp" },
			hints = { dnf = "libwebp-tools", pacman = "libwebp-utils", apt = "webp" },
		},
	},
	tags = { "c", "library", "cli", "graphics", "image", "webp" },
	sources = {
		{
			url = "https://storage.googleapis.com/downloads.webmproject.org/releases/webp/libwebp-"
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
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/giflib:dev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/ninja",
					"zoi:@core/zlib",
				},
			},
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
					"zoi:@core/libwebp",
				},
			},
			utils = {
				required = {
					"zoi:@core/giflib",
					"zoi:@core/glibc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libwebp",
				},
			},
		},
	},
})

local src = "libwebp-" .. version
local utils_files = { "usr/bin", "usr/share/man/man1" }

function build()
	once.run("built", function()
		sh.run(
			[[
			export CFLAGS="${CFLAGS:-} -DNDEBUG" CXXFLAGS="${CXXFLAGS:-} -DNDEBUG"
			cmake -S "$SRC" -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib \
				-DCMAKE_BUILD_TYPE=None -DBUILD_SHARED_LIBS=ON -DCMAKE_SKIP_INSTALL_RPATH=ON \
				-DWEBP_BUILD_CWEBP=ON -DWEBP_BUILD_DWEBP=ON -DWEBP_BUILD_EXTRAS=OFF \
				-DWEBP_BUILD_GIF2WEBP=ON -DWEBP_BUILD_IMG2WEBP=ON -DWEBP_BUILD_VWEBP=OFF \
				-DCMAKE_DISABLE_FIND_PACKAGE_TIFF=ON
			cmake --build build -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files.
	sh.run([[DESTDIR="$ROOT" cmake --install build]])
	if sub == "main" then
		files.keep({ "usr/lib/lib*.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/lib*.so", "usr/lib/pkgconfig", "usr/share/WebP" })
	elseif sub == "utils" then
		files.keep(utils_files)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/PATENTS")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			ctest --test-dir build --output-on-failure -j"$(nproc)"
			test -e "$ROOT/usr/lib/libwebp.so.7"
			test -e "$ROOT/usr/lib/libsharpyuv.so.0"
		]],
		dev = [[
			test -f "$ROOT/usr/include/webp/encode.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libwebp)" = "$VER"
		]],
		-- A 16x16 PPM through cwebp, webpinfo and dwebp, back to the same
		-- size.
		utils = [[
			export LD_LIBRARY_PATH="$PWD/build"
			w="$(mktemp -d "$PWD/webp-test.XXXXXX")"
			{ printf 'P6\n16 16\n255\n'; head -c 768 /dev/zero | tr '\0' '\100'; } > "$w/in.ppm"
			"$ROOT/usr/bin/cwebp" -quiet "$w/in.ppm" -o "$w/out.webp"
			"$ROOT/usr/bin/webpinfo" "$w/out.webp" | grep -q 'Width: 16'
			"$ROOT/usr/bin/dwebp" "$w/out.webp" -ppm -o "$w/out.ppm"
			head -2 "$w/out.ppm" | grep -qx '16 16'
			rm -rf "$w"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
