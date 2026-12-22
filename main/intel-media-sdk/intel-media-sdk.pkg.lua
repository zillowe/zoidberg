local version = ZOI.VERSION or "23.2.2"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the intel-mediasdk-23.2.2 tag; the hash matches
-- Fedora's sources file and Gentoo's Manifest (sha512; Arch Linux's
-- PKGBUILD has its sha256). Upstream signs nothing. patches/ holds Arch
-- Linux's patches, whose sha256 match the PKGBUILD: upstream's
-- reproducible-build fix (pull request 2688), libcttmetrics built static
-- only, and GCC 13 and 15 fixes.
local sha512 =
	"d4cfebee4f689b93c0171775ff2bab449f801c55822c5b800fe3217653d197216cf2a95dea115cf51f308e158adea7a271f03081b011e024c16bf7915fdcd586"

-- Intel Media SDK, the legacy Quick Sync Video runtime for Intel GPUs from
-- Broadwell to Rocket Lake (Gen8 to Gen12), as Arch Linux builds it: the
-- runtime (libmfxhw64, which the oneVPL dispatcher in core/libvpl loads
-- on those GPUs, through @main/intel-media-driver's VA-API driver), its
-- plugins, the samples and tools (in /usr/lib/mfx), Wayland and X11 DRI3
-- output, and the old libmfx dispatcher. Upstream archived the project in
-- 2023 (oneVPL and @main/vpl-gpu-rt replace it from Tiger Lake on); Arch
-- Linux and Fedora still ship it for older GPUs. It is x86-64 only.
-- Left off, as in Arch Linux: OpenCL (the samples' OpenCL filters) and
-- ITT instrumentation. Upstream's tests (Google Test, bundled) run in
-- test(), as Arch Linux's check(). Split as Arch Linux splits it:
--   main:   the runtime, plugins, samples and tools [intel-media-sdk]
--   libmfx: the libmfx dispatcher, its headers and pkg-config files
--           [libmfx]

metadata({
	name = "intel-media-sdk",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Legacy Intel Quick Sync Video runtime for Intel GPUs from Broadwell to Rocket Lake",
	website = "https://github.com/Intel-Media-SDK/MediaSDK",
	git = "https://github.com/Intel-Media-SDK/MediaSDK",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Intel Corporation",
		website = "https://github.com/Intel-Media-SDK/MediaSDK",
	},
	sub_packages = { "main", "libmfx" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		libmfx = {},
	},
	sub_provides = {
		main = { "libmfxhw64.so" },
		libmfx = { "libmfx.so" },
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
			libs = { "libmfxhw64.so.1" },
			hints = { dnf = "intel-mediasdk", pacman = "intel-media-sdk", apt = "libmfx-gen1.2" },
		},
		libmfx = {
			libs = { "libmfx.so.1" },
			hints = { dnf = "intel-mediasdk", pacman = "libmfx", apt = "libmfx1" },
		},
	},
	tags = { "c++", "library", "video", "hardware-acceleration", "intel", "qsv" },
	sources = {
		{
			url = "https://github.com/Intel-Media-SDK/MediaSDK/archive/intel-mediasdk-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{ path = "patches/010-intel-media-sdk-fix-reproducible-build.patch" },
		{ path = "patches/020-intel-media-sdk-libcttmetrics-static-only.patch" },
		{ path = "patches/030-intel-media-sdk-gcc13-fix.patch" },
		{ path = "patches/040-intel-media-sdk-gcc15-fix.patch" },
	},
	ci = { tags = { ["linux-amd64"] = "saas-linux-2xlarge-amd64", linux = "saas-linux-2xlarge-amd64" }, timeout = "5h" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/libdrm",
					"zoi:@core/libpciaccess:dev",
					"zoi:@core/libva",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@main/intel-media-driver",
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
					"zoi:@core/libdrm",
					"zoi:@core/libva",
					"zoi:@core/wayland",
					"zoi:@main/intel-media-driver",
					"zoi:@main/intel-media-sdk:libmfx",
				},
			},
			libmfx = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
				},
			},
		},
	},
})

local src = "MediaSDK-intel-mediasdk-" .. version
local libmfx_files = {
	"usr/include/mfx",
	"usr/lib/libmfx.so*",
	"usr/lib/pkgconfig/libmfx.pc",
	"usr/lib/pkgconfig/mfx.pc",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			for p in 010-*.patch 020-*.patch 030-*.patch 040-*.patch; do
				patch -d "$SRC" -Np1 -i "../$p"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		-- Arch Linux's flags: assertions off.
		sh.run(
			[[
			export CFLAGS="${CFLAGS:-} -DNDEBUG"
			export CXXFLAGS="${CXXFLAGS:-} -DNDEBUG"
			cmake -S "$SRC" -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr \
				-DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_BUILD_TYPE=None \
				-DCMAKE_POLICY_VERSION_MINIMUM=3.5.0 \
				-DBUILD_ALL=ON \
				-DBUILD_TOOLS=ON \
				-DENABLE_ITT=OFF \
				-DENABLE_OPENCL=OFF \
				-DENABLE_WAYLAND=ON \
				-DENABLE_X11_DRI3=ON \
				-DMFX_APPS_DIR=/usr/lib/mfx \
				-Wno-dev
		]],
			{ SRC = src }
		)
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		sh.run([[mv "$ROOT/usr/lib/libcttmetrics.a" "$ROOT/usr/lib/mfx/samples/"]])
		files.remove(libmfx_files)
	elseif sub == "libmfx" then
		files.keep(libmfx_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's unit tests (Arch Linux's check()), then the staged
		-- runtime.
		cmake.test("build")
		sh.run([[
			test -e "$ROOT/usr/lib/libmfxhw64.so.1"
			readelf -d "$ROOT/usr/lib/libmfxhw64.so.1" | grep -q 'NEEDED.*\[libva\.so'
			test -x "$ROOT/usr/lib/mfx/samples/sample_decode"
		]])
	elseif sub == "libmfx" then
		sh.run([[
			test -e "$ROOT/usr/lib/libmfx.so.1"
			test -f "$ROOT/usr/include/mfx/mfxvideo.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libmfx
		]])
	end
	return true
end
