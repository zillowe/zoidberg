local version = ZOI.VERSION or "0.10.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches the AUR's svt-jpeg-xs
-- PKGBUILD (SHA256; Arch Linux itself does not package it). Upstream signs
-- nothing.
local sha256 = "ae04de9afe2c086a15da85ff7473ec1db127c380081c11c8860f958e8454f0ff"

-- SVT-JPEG-XS, Intel's JPEG XS (ISO/IEC 21122) encoder and decoder, as the
-- AUR builds it: shared, with its -Werror dropped (the AUR's patch,
-- patches/), no -march=native (NATIVE=OFF), the x86-64 assembly through
-- NASM (on arm64 upstream's NEON code is used and NASM is idle), the bundled
-- cpuinfo linked in statically, and the sample encoder and decoder apps.
-- gst-plugins-bad's svtjpegxs elements use it.
--   main: libSvtJpegxs.so.0, SvtJpegxsEncApp and SvtJpegxsDecApp
--   dev:  the headers, .so link and pkg-config file

metadata({
	name = "svt-jpeg-xs",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Scalable Video Technology implementation of the JPEG XS (ISO/IEC 21122) codec",
	website = "https://github.com/OpenVisualCloud/SVT-JPEG-XS",
	git = "https://github.com/OpenVisualCloud/SVT-JPEG-XS",
	license = "BSD-2-Clause-Patent",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Intel Corporation",
		website = "https://github.com/OpenVisualCloud",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "SvtJpegxsEncApp", "SvtJpegxsDecApp" },
		dev = {},
	},
	sub_provides = {
		main = { "libSvtJpegxs.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "library", "video", "codec", "jpeg-xs" },
	sources = {
		{
			url = "https://github.com/OpenVisualCloud/SVT-JPEG-XS/archive/v"
				.. version
				.. "/svt-jpeg-xs-"
				.. version
				.. ".tar.gz",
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
					"zoi:@core/nasm",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/svt-jpeg-xs",
				},
			},
		},
	},
})

local src = "SVT-JPEG-XS-" .. version
local dev_files = { "usr/include", "usr/lib/libSvtJpegxs.so", "usr/lib/pkgconfig" }

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/010-svt-jpeg-xs-remove-werror.patch"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DNATIVE=OFF",
			"-DBUILD_SHARED_LIBS=ON",
			"-DBUILD_APPS=ON",
			"-Wno-author",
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

	zlicense(src .. "/LICENSE.md")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- No unit tests are built (they need the bundled googletest): a
		-- generated 64x64 YUV 4:2:0 frame goes through the staged encoder
		-- and decoder apps.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libSvtJpegxs.so.0"
			head -c 6144 /dev/urandom > t.yuv
			"$ROOT/usr/bin/SvtJpegxsEncApp" -i t.yuv -b t.jxs -w 64 -h 64 --input-depth 8 --colour-format yuv420 --bpp 3
			test -s t.jxs
			"$ROOT/usr/bin/SvtJpegxsDecApp" -i t.jxs -o t.out.yuv
			test -s t.out.yuv
			rm t.yuv t.jxs t.out.yuv
		]],
		dev = [[
			test -d "$ROOT/usr/include/svt-jpegxs"
			ls "$ROOT"/usr/lib/pkgconfig/*.pc >/dev/null
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
