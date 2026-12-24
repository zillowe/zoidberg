local version = ZOI.VERSION or "13.1.15.0"
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512) for upstream's release
-- tarball. Upstream publishes no signature.
local sha512 =
	"3acf4343c2c0d747a42f75132fcf09748017ef4c9206a8fb36f333811dce02878a8607893f3d04fdb7fe472e326ed2d76d0a840531c0f55f4eb80eb32cb55057"

-- FFmpeg's version of the NVIDIA codec API headers (NVENC, NVDEC, CUDA
-- driver API), as Arch Linux installs them, with the licence text
-- extracted from nvEncodeAPI.h. Header-only: FFmpeg loads the driver's
-- libraries at run time, so nothing proprietary is built or shipped.
-- core/ffmpeg builds against them (--enable-nvdec, --enable-nvenc,
-- --enable-cuda-llvm).

metadata({
	name = "ffnvcodec-headers",
	repo = "core",
	version = version,
	revision = "1",
	description = "FFmpeg's version of the NVIDIA codec API headers",
	website = "https://github.com/FFmpeg/nv-codec-headers",
	git = "https://git.videolan.org/git/ffmpeg/nv-codec-headers.git",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The FFmpeg developers and NVIDIA Corporation",
		website = "https://github.com/FFmpeg/nv-codec-headers",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "headers", "video", "gpu", "nvidia" },
	sources = {
		{
			url = "https://github.com/FFmpeg/nv-codec-headers/releases/download/n"
				.. version
				.. "/nv-codec-headers-"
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
					"zoi:@core/make",
				},
			},
		},
	},
})

local src = "nv-codec-headers-" .. version

function build()
	sh.run(
		[[
		make PREFIX=/usr LIBDIR=lib -C "$SRC"
		# As Arch Linux: the licence is the comment at the top of
		# nvEncodeAPI.h.
		sed -n '4,25p' "$SRC/include/ffnvcodec/nvEncodeAPI.h" | sed '1,22s/^.\{,3\}//' > LICENSE
	]],
		{ SRC = src }
	)
end

function package()
	sh.run([[make PREFIX=/usr LIBDIR=lib DESTDIR="$ROOT" -C "$SRC" install]], { SRC = src })
	zlicense("LICENSE")
end

function test()
	sh.run(
		[[
		test -f "$ROOT/usr/include/ffnvcodec/nvEncodeAPI.h"
		test -f "$ROOT/usr/include/ffnvcodec/dynlink_cuda.h"
		grep -q 'Permission is hereby granted' LICENSE
		test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion ffnvcodec | cut -d. -f1-4)" = "$VER"
	]],
		{ VER = version }
	)
	return true
end
