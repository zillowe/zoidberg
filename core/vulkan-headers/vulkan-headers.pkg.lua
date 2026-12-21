local version = ZOI.VERSION or "1.4.360"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.4.360 tag, pinned by hash; it matches Alpine
-- Linux's APKBUILD (sha512). Upstream publishes no tarball or signature
-- (Arch Linux builds the vulkan-sdk git tag).
local sha512 =
	"fb6c84ff6a344cdd12c667038208b66ab04f88c3094c4d533ee6aae01d27bec1b0f01c7b6a89fee25d15b482721792fd8b0406442e16a32872d37c77280b12c2"

-- As Arch Linux: the Vulkan C and C++ (Vulkan-Hpp) headers, the API registry
-- (XML and its Python tools, byte-compiled) and the CMake files. The Vulkan
-- loader, headers and tools follow the release tags Alpine Linux packages
-- (v1.4.360), since only Alpine publishes hashes for tarballs of them.

metadata({
	name = "vulkan-headers",
	repo = "core",
	version = version,
	revision = "1",
	description = "Vulkan header files and API registry",
	website = "https://www.vulkan.org/",
	git = "https://github.com/KhronosGroup/Vulkan-Headers",
	license = "Apache-2.0 OR MIT",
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
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "vulkan-headers", pacman = "vulkan-headers", apt = "libvulkan-dev" },
	},
	tags = { "c", "c++", "headers", "vulkan", "graphics" },
	sources = {
		{
			url = "https://github.com/KhronosGroup/Vulkan-Headers/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "vulkan-headers-" .. version .. ".tar.gz",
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
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		optional = {
			"zoi:@core/python: the registry tools",
		},
	},
})

local src = "Vulkan-Headers-" .. version

function build()
	cmake.configure(src, "build", {
		"-DCMAKE_INSTALL_SYSCONFDIR=/etc",
		"-DCMAKE_SKIP_INSTALL_RPATH=ON",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	sh.run([[
		python3 -m compileall -q -d /usr "$ROOT/usr"
		python3 -O -m compileall -q -d /usr "$ROOT/usr"
	]])
	zlicense(src .. "/LICENSES/MIT.txt")
	zlicense(src .. "/LICENSES/Apache-2.0.txt")
end

function test()
	-- A program built against the staged headers reports their version,
	-- which matches the package's.
	sh.run(
		[[
		w="$(mktemp -d "$PWD/vulkan-headers-test.XXXXXX")"
		cat > "$w/t.c" <<'EOF'
#include <stdio.h>
#include <vulkan/vulkan.h>
int main(void) {
	printf("%u.%u.%u\n", VK_API_VERSION_MAJOR(VK_HEADER_VERSION_COMPLETE),
		VK_API_VERSION_MINOR(VK_HEADER_VERSION_COMPLETE), VK_HEADER_VERSION);
	return 0;
}
EOF
		cc -I"$ROOT/usr/include" "$w/t.c" -o "$w/t"
		test "$("$w/t")" = "$VER"
		test -f "$ROOT/usr/include/vulkan/vulkan.hpp"
		test -f "$ROOT/usr/share/vulkan/registry/vk.xml"
		test -f "$ROOT/usr/share/cmake/VulkanHeaders/VulkanHeadersConfig.cmake"
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
