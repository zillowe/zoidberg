local version = ZOI.VERSION or "2026.05.29"
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest (SHA512; Arch Linux's sha256 pins the
-- same file) for GitHub's archive of the tag. Upstream publishes no
-- signature.
local sha512 =
	"65908880c36e75fe7d11cf326f4a6e67d2b36b06a405eb331b66d02a8ea43c9eee8b82be955cfb2c4538332b6ca1586af76dfcd44ec92aed5cf9131142aead34"

-- The Khronos OpenCL C headers, as Arch Linux installs them (CMake: the
-- headers, CMake package and pkg-config file). core/ocl-icd and
-- core/ffmpeg (--enable-opencl) build against them.

metadata({
	name = "opencl-headers",
	repo = "core",
	version = version,
	revision = "1",
	description = "OpenCL C API headers (Khronos)",
	website = "https://www.khronos.org/registry/OpenCL/",
	git = "https://github.com/KhronosGroup/OpenCL-Headers",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Khronos Group",
		website = "https://www.khronos.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "headers", "opencl", "gpu" },
	sources = {
		{
			url = "https://github.com/KhronosGroup/OpenCL-Headers/archive/v" .. version .. ".tar.gz",
			name = "opencl-headers-" .. version .. ".tar.gz",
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
					"zoi:@core/ninja",
				},
			},
		},
	},
})

local src = "OpenCL-Headers-" .. version

function build()
	sh.run(
		[[
		cmake -S "$SRC" -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib \
			-DCMAKE_BUILD_TYPE=None -DBUILD_TESTING=ON
		cmake --build build -j"$(nproc)"
	]],
		{ SRC = src }
	)
end

function package()
	sh.run([[DESTDIR="$ROOT" cmake --install build]])
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests compile every header as C; then the staged files.
	sh.run([[
		ctest --test-dir build --output-on-failure -j"$(nproc)"
		test -f "$ROOT/usr/include/CL/cl.h"
		test -f "$ROOT/usr/include/CL/cl_ext.h"
		ls "$ROOT"/usr/share/pkgconfig/OpenCL-Headers.pc "$ROOT"/usr/share/cmake/OpenCLHeaders >/dev/null
	]])
	return true
end
