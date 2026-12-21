local version = ZOI.VERSION or "1.4.360"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.4.360 tag, pinned by hash; it matches Alpine
-- Linux's APKBUILD (sha512). Upstream publishes no tarball or signature
-- (Arch Linux builds the vulkan-sdk git tag).
local sha512 =
	"1a0d01f0c3cd1ff585066fb82ac7cf9b87a553ab5c6b2916fdd281d7df6bd088c2a9a750634450b643c477c35f825e698f505c8cc2c91d11059b2989e16a40df"

-- As Arch Linux: vulkaninfo and the vkcube demos (X11 and Wayland), built
-- against @core/vulkan-headers and @core/vulkan-icd-loader of the same
-- release, @main/volk, and glslang for the cube's shaders; without the mock
-- driver (BUILD_ICD=OFF). Upstream's tests need googletest.

metadata({
	name = "vulkan-tools",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Vulkan tools and utilities",
	website = "https://www.vulkan.org/",
	git = "https://github.com/KhronosGroup/Vulkan-Tools",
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
	bins = { "vulkaninfo", "vkcube", "vkcubepp" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "vulkaninfo" },
		hints = { dnf = "vulkan-tools", pacman = "vulkan-tools", apt = "vulkan-tools" },
	},
	tags = { "c++", "cli", "vulkan", "graphics" },
	sources = {
		{
			url = "https://github.com/KhronosGroup/Vulkan-Tools/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "vulkan-tools-" .. version .. ".tar.gz",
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
					"zoi:@core/glslang",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/spirv-tools",
					"zoi:@core/vulkan-headers",
					"zoi:@core/vulkan-icd-loader",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@main/volk",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/vulkan-icd-loader",
			"zoi:@core/wayland",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxcb",
		},
	},
	test = {
		required = {
			-- lavapipe, the CPU driver vulkaninfo reports in test()
			"zoi:@main/mesa:vulkan-swrast",
		},
	},
})

local src = "Vulkan-Tools-" .. version

function build()
	cmake.configure(src, "build", {
		"-DCMAKE_BUILD_TYPE=Release",
		"-DCMAKE_INSTALL_SYSCONFDIR=/etc",
		"-DCMAKE_SKIP_INSTALL_RPATH=ON",
		"-DBUILD_ICD=OFF",
		"-DBUILD_CUBE=ON",
		"-DBUILD_VULKANINFO=ON",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- The staged vulkaninfo lists lavapipe (no GPU or display needed).
	sh.run([[
		VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json \
			"$ROOT/usr/bin/vulkaninfo" --summary | grep -q 'PHYSICAL_DEVICE_TYPE_CPU'
		test -x "$ROOT/usr/bin/vkcube"
	]])
	return true
end
