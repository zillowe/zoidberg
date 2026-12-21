local version = ZOI.VERSION or "1.4.360"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.4.360 tag, pinned by hash; it matches Alpine
-- Linux's APKBUILD (vulkan-loader, sha512). Upstream publishes no tarball or
-- signature (Arch Linux builds the vulkan-sdk git tag).
local sha512 =
	"035b76e82235d1a56655577b09c818e6394ae19f1fd6cfaa283259e7bec7600af14ae879ed91005db32331c9735abea87b97f7620d0690cbe61f90d20659074e"

-- As Arch Linux: libvulkan, the loader that finds the installed drivers
-- (ICDs, /usr/share/vulkan/icd.d) and layers, with the XCB, Xlib and Wayland
-- window-system interfaces, against @core/vulkan-headers of the same
-- release. Unlike Arch Linux (which configures without them), upstream's
-- tests are built and run: they expect a GoogleTest source tree in
-- external/, so build() points them at @core/gtest's CMake package instead.
-- test() also checks the staged library: it loads and reports the instance
-- version with no driver installed.

metadata({
	name = "vulkan-icd-loader",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Vulkan Installable Client Driver (ICD) Loader",
	website = "https://www.vulkan.org/",
	git = "https://github.com/KhronosGroup/Vulkan-Loader",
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
	provides = { "libvulkan.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libvulkan.so.1" },
		hints = { dnf = "vulkan-loader", pacman = "vulkan-icd-loader", apt = "libvulkan1" },
	},
	tags = { "c", "library", "vulkan", "graphics" },
	sources = {
		{
			url = "https://github.com/KhronosGroup/Vulkan-Loader/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "vulkan-icd-loader-" .. version .. ".tar.gz",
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
					-- upstream's tests
					"zoi:@core/gtest:dev",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/lxml",
					"zoi:@core/vulkan-headers",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/libxrandr:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

local src = "Vulkan-Loader-" .. version

function build()
	-- The tests build GoogleTest from ${GOOGLETEST_INSTALL_DIR} (a checkout
	-- in external/); find the installed copy and link its target instead.
	-- Both edits are idempotent.
	sh.run(
		[[
		sed -i '/GOOGLETEST_INSTALL_DIR}\/googletest"/,/^endif()/c\find_package(GTest REQUIRED)' \
			"$SRC/tests/CMakeLists.txt"
		sed -i 's/PUBLIC gtest /PUBLIC GTest::gtest /' "$SRC/tests/framework/CMakeLists.txt"
		grep -q '^find_package(GTest REQUIRED)' "$SRC/tests/CMakeLists.txt"
		grep -q 'PUBLIC GTest::gtest ' "$SRC/tests/framework/CMakeLists.txt"
	]],
		{ SRC = src }
	)
	cmake.configure(src, "build", {
		"-DCMAKE_BUILD_TYPE=Release",
		"-DCMAKE_INSTALL_SYSCONFDIR=/etc",
		"-DCMAKE_SKIP_INSTALL_RPATH=ON",
		"-DBUILD_WSI_XCB_SUPPORT=ON",
		"-DBUILD_WSI_XLIB_SUPPORT=ON",
		"-DBUILD_WSI_WAYLAND_SUPPORT=ON",
		"-DBUILD_TESTS=ON",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- Upstream's tests, then: the staged loader answers
	-- vkEnumerateInstanceVersion (no driver is needed for it) with the
	-- release's minor version or later.
	cmake.test("build")
	sh.run([[
		w="$(mktemp -d "$PWD/vulkan-loader-test.XXXXXX")"
		cat > "$w/t.c" <<'EOF'
#include <stdio.h>
#include <vulkan/vulkan.h>
int main(void) {
	uint32_t v = 0;
	if (vkEnumerateInstanceVersion(&v) != VK_SUCCESS) return 1;
	printf("%u.%u\n", VK_API_VERSION_MAJOR(v), VK_API_VERSION_MINOR(v));
	return VK_API_VERSION_MINOR(v) >= 4 ? 0 : 1;
}
EOF
		cc "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -lvulkan
		LD_LIBRARY_PATH="$ROOT/usr/lib" VK_ICD_FILENAMES=/nonexistent "$w/t"
		test -e "$ROOT/usr/lib/libvulkan.so.1"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" vulkan
		rm -rf "$w"
	]])
	return true
end
