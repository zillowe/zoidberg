local version = ZOI.VERSION or "1.17.0"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512) for GitHub's archive of
-- the tag. Upstream publishes no signature (Arch Linux builds the git tag).
local sha512 =
	"be98d1b913575e538fefefe657c9944df85118fe2d0558361495a72c75ac6a2251048cb645fca49e60d6941c823a923f31d4ebc4de9b778008c267c42805b339"

-- As Arch Linux builds it: VP8 and VP9 (high bit depth, temporal
-- denoising), post-processing, run-time CPU detection, shared only, with
-- vpxenc and vpxdec. Not built: upstream's unit tests (they download test
-- vectors and streams). core/ffmpeg links it (--enable-libvpx).

metadata({
	name = "libvpx",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "VP8 and VP9 video codec",
	website = "https://www.webmproject.org/",
	git = "https://chromium.googlesource.com/webm/libvpx",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The WebM Project authors",
		website = "https://www.webmproject.org/",
	},
	-- main: libvpx.so.12, vpxenc and vpxdec
	-- dev: the headers, libvpx.so and the pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "vpxdec", "vpxenc" },
		dev = {},
	},
	sub_provides = {
		main = { "libvpx.so" },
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
			libs = { "libvpx.so.12" },
			hints = { dnf = "libvpx", pacman = "libvpx", apt = "libvpx12" },
		},
	},
	tags = { "c", "library", "cli", "video", "codec", "vp9" },
	sources = {
		{
			url = "https://github.com/webmproject/libvpx/archive/v" .. version .. ".tar.gz",
			name = "libvpx-v" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/nasm",
					"zoi:@core/perl",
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
					"zoi:@core/libvpx",
				},
			},
		},
	},
})

local src = "libvpx-" .. version

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			./configure --prefix=/usr --disable-install-docs --disable-install-srcs \
				--disable-unit-tests --enable-pic --enable-postproc --enable-runtime-cpu-detect \
				--enable-shared --disable-static --enable-vp8 --enable-vp9 \
				--enable-vp9-highbitdepth --enable-vp9-temporal-denoising
			make -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole (upstream's DIST_DIR, as Arch Linux), then each
	-- sub-package keeps its files.
	sh.run([[make -C "$SRC" DIST_DIR="$ROOT/usr" install]], { SRC = src })
	if sub == "main" then
		files.keep({ "usr/lib/libvpx.so.*", "usr/bin" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libvpx.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/LICENSE")
	zlicense(src .. "/PATENTS")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged vpxenc encodes two grey 64x64 frames to VP8 and VP9 and
		-- vpxdec decodes them back to the same size.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			w="$(mktemp -d "$PWD/vpx-test.XXXXXX")"
			head -c 12288 /dev/zero | tr '\0' '\200' > "$w/in.yuv"
			for codec in vp8 vp9; do
				"$ROOT/usr/bin/vpxenc" --codec=$codec --i420 -w 64 -h 64 --limit=2 --ivf -o "$w/$codec.ivf" "$w/in.yuv"
				"$ROOT/usr/bin/vpxdec" --i420 --rawvideo -o "$w/$codec.yuv" "$w/$codec.ivf"
				test "$(wc -c < "$w/$codec.yuv")" -eq 12288
			done
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/vpx/vpx_encoder.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion vpx)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
