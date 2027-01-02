local version = ZOI.VERSION or "2026.12.21"
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest (SHA512; Arch Linux's sha256 pins the
-- same file) for GitHub's archive of the tag. Upstream publishes no
-- signature.
local sha512 =
	"e5897fa145cf4ec3af3c60f64059f743141fae525fb4341ca0829a7741bc0a41ccb5ae54ad7937704bbef786aea5dbab8885e72ff86f36946ce36d64ca78495f"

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
