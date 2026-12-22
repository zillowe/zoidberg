-- Version: always @main/intel-media-driver's (the same release, archive and
-- hash); update both recipes together.
local version = ZOI.VERSION or "26.3.5"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the intel-media-26.3.5 tag, pinned by hash; it
-- matches Alpine Linux's APKBUILD (sha512; Arch Linux pins it by sha256).
-- Upstream publishes no signature.
local sha512 =
	"29d1032a1fe46e2102e337a826980bf9395cac161b60fee9b07ed9e784da01cdf5c3db2ac0e95300ce8900108bec2f66686058122ad75067639fcb2e4f66712a"

-- iHD, the VA-API driver for Intel GPUs from Broadwell on, exactly as Arch
-- Linux builds intel-media-driver: with ENABLE_NONFREE_KERNELS (upstream's
-- default), which @main/intel-media-driver leaves off. That adds the
-- shader-assisted encoding (the VME/"PAK and ENC" paths older GPUs use for
-- H.264, HEVC and VP8/VP9 encoding), and the video processing kernels
-- (scaling, colour conversion, denoise, composition on the EUs).
--
-- Prebuilt components in a source build (Zoidberg guidelines, 3.4): with
-- ENABLE_NONFREE_KERNELS the build compiles in GPU kernels that the source
-- tree ships only as prebuilt binaries (C arrays of compiled EU kernels in
-- the codec/kernel, vp/kernel and cm kernel directories of media_driver and
-- media_softlet, for each GPU generation), whose shader sources Intel does
-- not publish. They are part of the release archive itself, under the
-- same MIT licence as the rest; everything else is built from source, as
-- in @main/intel-media-driver. That is why this package is in extra.
--
-- Provides and conflicts with @main/intel-media-driver (the same files).

metadata({
	name = "intel-media-driver-nonfree",
	repo = "extra",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Intel Media Driver for VAAPI (Broadwell and newer iGPUs), with the prebuilt GPU kernels",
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
	provides = { "intel-media-driver", "libigfxcmrt.so" },
	conflicts = { "intel-media-driver" },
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
	compat = {
		hints = { dnf = "intel-media-driver", pacman = "intel-media-driver", apt = "intel-media-va-driver-non-free" },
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
	-- As Arch Linux (and @main/intel-media-driver, but for the kernels).
	cmake.configure(src, "build", {
		"-DINSTALL_DRIVER_SYSCONF=OFF",
		"-DMEDIA_BUILD_FATAL_WARNINGS=OFF",
		"-DENABLE_NONFREE_KERNELS=ON",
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
	-- memory management library; the build had the prebuilt kernels on;
	-- the CM runtime's pkg-config file.
	sh.run([[
		drv="$ROOT/usr/lib/dri/iHD_drv_video.so"
		nm -D --defined-only "$drv" | grep -q ' __vaDriverInit_1_'
		readelf -d "$drv" | grep -q 'libigdgmm.so'
		grep -q '^ENABLE_NONFREE_KERNELS:BOOL=ON$' build/CMakeCache.txt
		! test -e "$ROOT/etc/profile.d/intel-media.sh"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" igfxcmrt
	]])
	return true
end
