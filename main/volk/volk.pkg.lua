local version = ZOI.VERSION or "1.4.341.0"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the vulkan-sdk-1.4.341.0 tag, pinned by hash; it
-- matches Alpine Linux's APKBUILD (sha512). Upstream publishes no tarball
-- or signature (Arch Linux builds the git tag of a later SDK).
local sha512 =
	"188fdbadff7dd99d1e04519f26dffc85f4d45e2af69d84a4806ee4bc02322a4099002211f327775ec20380744afe3ca7f41eb62dc7763cd8dc5ba8920fb8ef20"

-- As Arch Linux: the volk meta-loader as a static library with its header,
-- source (for header-only use) and CMake package, which @main/vulkan-tools
-- builds against. It checks every entry point against the Vulkan headers
-- it is compiled with, so it works with the newer @core/vulkan-headers.

metadata({
	name = "volk",
	repo = "main",
	version = version,
	revision = "1",
	description = "Meta loader for Vulkan API",
	website = "https://github.com/zeux/volk",
	git = "https://github.com/zeux/volk",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Arseny Kapoulkine",
		website = "https://github.com/zeux/volk",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "volk-devel", pacman = "volk", apt = "libvolk-dev" },
	},
	tags = { "c", "library", "vulkan", "graphics" },
	sources = {
		{
			url = "https://github.com/zeux/volk/archive/refs/tags/vulkan-sdk-" .. version .. ".tar.gz",
			name = "volk-" .. version .. ".tar.gz",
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
					"zoi:@core/vulkan-headers",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/vulkan-headers",
		},
	},
})

local src = "volk-vulkan-sdk-" .. version

function build()
	cmake.configure(src, "build", {
		"-DCMAKE_BUILD_TYPE=Release",
		"-DCMAKE_INSTALL_SYSCONFDIR=/etc",
		"-DCMAKE_SKIP_INSTALL_RPATH=ON",
		"-DVOLK_INSTALL=ON",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE.md")
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then a program built
	-- against the staged library initializes volk (it loads libvulkan when
	-- present and reports its absence otherwise).
	sh.run([[
		ctest --test-dir build --output-on-failure
		w="$(mktemp -d "$PWD/volk-test.XXXXXX")"
		printf '#include <volk.h>\nint main(void) { VkResult r = volkInitialize(); return (r == VK_SUCCESS) != (volkGetInstanceVersion() != 0); }\n' > "$w/t.c"
		cc -I"$ROOT/usr/include" "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -lvolk -ldl
		"$w/t"
		test -f "$ROOT/usr/include/volk.c"
		test -f "$ROOT/usr/lib/cmake/volk/volkConfig.cmake"
		rm -rf "$w"
	]])
	return true
end
