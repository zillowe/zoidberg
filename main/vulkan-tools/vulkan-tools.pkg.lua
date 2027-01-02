local version = ZOI.VERSION or "1.4.372"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.4.360 tag, pinned by hash; it matches Alpine
-- Linux's APKBUILD (sha512). Upstream publishes no tarball or signature
-- (Arch Linux builds the vulkan-sdk git tag).
local sha512 =
	"ee91655a5b20822602a90733e80e763335d331400c5813091ea3b919f66a1696909126db10b7050335f7b4e4d519b0984a89ae37f3a3849d242b89a68caafc84"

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
