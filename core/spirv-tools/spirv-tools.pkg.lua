local version = ZOI.VERSION or "1.4.370.0"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the vulkan-sdk tag, pinned by hash; it matches
-- Gentoo's Manifest and Fedora's sources file (sha512). Upstream publishes no tarball
-- or signature (Arch Linux builds the git tag).
local sha512 =
	"b8543d2255eabd5496016150eb661ac01142012a09b2599b4fa26ac9ff692a19f669bd73ecc687bc3accc28a0753204642adb64ba17e6276aab6cd4496b5533f"

-- As Arch Linux: shared libraries (no static ones), the command-line tools,
-- built against @core/spirv-headers of the same SDK release, without
-- -Werror. Upstream's tests run as in Arch Linux and Alpine Linux: the
-- Python-driven ones (symbol exports, copyright headers, the test framework
-- and the spirv-opt and spirv-objdump tool tests). The GoogleTest unit tests stay off, as there:
-- they build googletest from a source tree in external/ (not @core/gtest)
-- and the optimizer tests also include Effcee (with RE2 and Abseil source
-- trees), which Zoidberg does not package. test() also exercises the staged
-- tools.

metadata({
	name = "spirv-tools",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "API and commands for processing SPIR-V modules",
	website = "https://www.khronos.org/spirv/",
	git = "https://github.com/KhronosGroup/SPIRV-Tools",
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
	bins = {
		"spirv-as",
		"spirv-cfg",
		"spirv-dis",
		"spirv-link",
		"spirv-lint",
		"spirv-objdump",
		"spirv-opt",
		"spirv-reduce",
		"spirv-val",
	},
	provides = { "libSPIRV-Tools-shared.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libSPIRV-Tools-shared.so" },
		commands = { "spirv-val" },
		hints = { dnf = "spirv-tools", pacman = "spirv-tools", apt = "spirv-tools" },
	},
	tags = { "c++", "library", "cli", "spirv", "vulkan", "graphics" },
	sources = {
		{
			url = "https://github.com/KhronosGroup/SPIRV-Tools/archive/refs/tags/vulkan-sdk-" .. version .. ".tar.gz",
			name = "spirv-tools-" .. version .. ".tar.gz",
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
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/spirv-headers",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
		},
	},
})

local src = "SPIRV-Tools-vulkan-sdk-" .. version

function build()
	cmake.configure(src, "build", {
		"-DCMAKE_INSTALL_SYSCONFDIR=/etc",
		"-DCMAKE_SKIP_INSTALL_RPATH=ON",
		"-DBUILD_SHARED_LIBS=ON",
		"-DSPIRV-Headers_SOURCE_DIR=/usr",
		"-DSPIRV_TOOLS_BUILD_STATIC=OFF",
		"-DSPIRV_WERROR=OFF",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (Arch Linux's check()), then a module is assembled,
	-- validated, optimized and disassembled with the staged tools and
	-- libraries.
	cmake.test("build")
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		w="$(mktemp -d "$PWD/spirv-tools-test.XXXXXX")"
		cat > "$w/t.spvasm" <<'EOF'
               OpCapability Shader
               OpMemoryModel Logical GLSL450
               OpEntryPoint GLCompute %main "main"
               OpExecutionMode %main LocalSize 1 1 1
       %void = OpTypeVoid
         %fn = OpTypeFunction %void
       %main = OpFunction %void None %fn
      %entry = OpLabel
               OpReturn
               OpFunctionEnd
EOF
		"$ROOT/usr/bin/spirv-as" "$w/t.spvasm" -o "$w/t.spv"
		"$ROOT/usr/bin/spirv-val" "$w/t.spv"
		"$ROOT/usr/bin/spirv-opt" -O "$w/t.spv" -o "$w/o.spv"
		"$ROOT/usr/bin/spirv-dis" "$w/o.spv" | grep -q 'OpEntryPoint GLCompute'
		test -e "$ROOT/usr/lib/libSPIRV-Tools-shared.so"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" SPIRV-Tools-shared
		rm -rf "$w"
	]]
	)
	return true
end
