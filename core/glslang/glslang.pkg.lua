local version = ZOI.VERSION or "1.4.341.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the vulkan-sdk-1.4.341.0 tag, pinned by hash; it
-- matches Alpine Linux's APKBUILD (sha512). Upstream publishes no tarball
-- or signature (Arch Linux builds the git tag).
local sha512 =
	"f243830836f0ba6f13d6e2ccb48cee3c41f8478e0315b190f3a8e607d3723e7e687102126131a7ecc6eed5899b9de1b69c76f6f795f0f13703931e5041c47906"

-- As Arch Linux: built twice, as static and as shared libraries (both are
-- installed, Arch's staticlibs option), against @core/spirv-tools
-- (ALLOW_EXTERNAL_SPIRV_TOOLS), with the unversioned .so.0 links Arch Linux
-- adds for programs built against older releases. The version is the one
-- Alpine Linux builds with spirv-tools 1.4.357.0 (see @core/spirv-headers).

metadata({
	name = "glslang",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "OpenGL and OpenGL ES shader front end and validator",
	website = "https://github.com/KhronosGroup/glslang",
	git = "https://github.com/KhronosGroup/glslang",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Khronos Group",
		website = "https://www.khronos.org/",
	},
	bins = { "glslang", "glslangValidator", "spirv-remap" },
	provides = { "libglslang.so", "libSPIRV.so", "libglslang-default-resource-limits.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "glslangValidator" },
		hints = { dnf = "glslang", pacman = "glslang", apt = "glslang-tools" },
	},
	tags = { "c++", "library", "cli", "glsl", "spirv", "vulkan", "graphics" },
	sources = {
		{
			url = "https://github.com/KhronosGroup/glslang/archive/refs/tags/vulkan-sdk-" .. version .. ".tar.gz",
			name = "glslang-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/python",
					"zoi:@core/spirv-headers",
					"zoi:@core/spirv-tools",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/spirv-tools",
		},
	},
})

local src = "glslang-vulkan-sdk-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build-static", {
			"-DALLOW_EXTERNAL_SPIRV_TOOLS=ON",
			"-DBUILD_SHARED_LIBS=OFF",
			"-DGLSLANG_TESTS=OFF",
		})
		cmake.build("build-static")
		cmake.configure(src, "build-shared", {
			"-DALLOW_EXTERNAL_SPIRV_TOOLS=ON",
			"-DBUILD_SHARED_LIBS=ON",
			"-DGLSLANG_TESTS=ON",
		})
		cmake.build("build-shared")
	end)
end

function package()
	-- The shared build last, so its programs and CMake files are kept.
	cmake.install("build-static")
	cmake.install("build-shared")
	sh.run([[
		cd "$ROOT/usr/lib"
		for lib in *.so; do
			[ -e "$lib.0" ] || ln -s "$lib" "$lib.0"
		done
	]])
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- Upstream's tests (the reference outputs, as Arch Linux's check()),
	-- then the staged validator compiles a compute shader to SPIR-V.
	sh.run([[
		ninja -C build-shared test
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		w="$(mktemp -d "$PWD/glslang-test.XXXXXX")"
		printf '#version 450\nlayout(local_size_x = 1) in;\nvoid main() {}\n' > "$w/t.comp"
		"$ROOT/usr/bin/glslangValidator" -V "$w/t.comp" -o "$w/t.spv"
		test "$(od -An -tx4 -N4 "$w/t.spv" | tr -d ' ')" = 07230203
		test -e "$ROOT/usr/lib/libglslang.a"
		test -e "$ROOT/usr/lib/libglslang.so"
		test -f "$ROOT/usr/include/glslang/Public/ShaderLang.h"
		rm -rf "$w"
	]])
	return true
end
