local version = ZOI.VERSION or "26.3.5"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the intel-media-26.3.5 tag, pinned by hash; it
-- matches Alpine Linux's APKBUILD (sha512; Arch Linux pins it by sha256).
-- Upstream publishes no signature.
local sha512 =
	"29d1032a1fe46e2102e337a826980bf9395cac161b60fee9b07ed9e784da01cdf5c3db2ac0e95300ce8900108bec2f66686058122ad75067639fcb2e4f66712a"

-- As Arch Linux: iHD, the VA-API driver for Intel GPUs from Broadwell on
-- (/usr/lib/dri/iHD_drv_video.so), and the C for Metal runtime
-- (libigfxcmrt), without the environment file in /etc and with warnings
-- not fatal. Unlike Arch Linux, the GPU kernels upstream ships only as
-- prebuilt binaries (ENABLE_NONFREE_KERNELS) are left out, as Debian's
-- intel-media-va-driver (its free build) does: decoding and most of the
-- hardware's fixed-function encoding work; some shader-assisted encoding
-- and processing features are unavailable. Intel GPUs exist on x86 only:
-- this package is for amd64.

metadata({
	name = "intel-media-driver",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Intel Media Driver for VAAPI (Broadwell and newer iGPUs)",
	website = "https://github.com/intel/media-driver",
	git = "https://github.com/intel/media-driver",
	license = "BSD-3-Clause AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Intel Corporation",
		website = "https://github.com/intel/media-driver",
	},
	provides = { "libigfxcmrt.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-xlarge-amd64",
			linux = "saas-linux-xlarge-amd64",
		},
	},
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "intel-media-driver", pacman = "intel-media-driver", apt = "intel-media-va-driver" },
	},
	tags = { "c++", "driver", "vaapi", "video", "intel", "hardware-acceleration" },
	sources = {
		{
			url = "https://github.com/intel/media-driver/archive/intel-media-" .. version .. ".tar.gz",
			name = "intel-media-driver-" .. version .. ".tar.gz",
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
					"zoi:@core/libva",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/intel-gmmlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/libva",
			"zoi:@main/intel-gmmlib",
		},
	},
})

local src = "media-driver-intel-media-" .. version

function build()
	cmake.configure(src, "build", {
		"-DINSTALL_DRIVER_SYSCONF=OFF",
		"-DMEDIA_BUILD_FATAL_WARNINGS=OFF",
		"-DENABLE_NONFREE_KERNELS=OFF",
		"-Wno-dev",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE.md")
end

function test()
	-- The staged driver exports libva's driver entry point and links the
	-- memory management library; the CM runtime's pkg-config file.
	sh.run([[
		drv="$ROOT/usr/lib/dri/iHD_drv_video.so"
		nm -D --defined-only "$drv" | grep -q ' __vaDriverInit_1_'
		readelf -d "$drv" | grep -q 'libigdgmm.so'
		! test -e "$ROOT/etc/profile.d/intel-media.sh"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" igfxcmrt
	]])
	return true
end
