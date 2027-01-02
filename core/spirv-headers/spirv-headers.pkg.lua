local version = ZOI.VERSION or "1.4.370.0"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the vulkan-sdk-1.4.357.0 tag, pinned by hash; it
-- matches Alpine Linux's APKBUILD (sha512). Upstream publishes no tarball
-- or signature (Arch Linux builds the git tag).
local sha512 =
	"fa95da45fca8d2562a129a261927a78668fbbbfc080cf55fd72f20e7f4ead76455cd600feeff68865a28a244726012ef08e63b4abd416162315586917247879a"

-- As Arch Linux: the SPIR-V headers, the machine-readable grammar (JSON) and
-- the CMake and pkg-config files. The Vulkan SDK's SPIR-V and GLSL packages
-- (spirv-headers, spirv-tools, glslang) follow the versions Alpine Linux
-- builds together, since only Alpine publishes hashes for tarballs of these
-- tags.

metadata({
	name = "spirv-headers",
	repo = "core",
	version = version,
	revision = "1",
	description = "SPIR-V header files and registry",
	website = "https://www.khronos.org/spirv/",
	git = "https://github.com/KhronosGroup/SPIRV-Headers",
	license = "MIT",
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
		hints = { dnf = "spirv-headers-devel", pacman = "spirv-headers", apt = "spirv-headers" },
	},
	tags = { "c", "headers", "spirv", "vulkan", "graphics" },
	sources = {
		{
			url = "https://github.com/KhronosGroup/SPIRV-Headers/archive/refs/tags/vulkan-sdk-" .. version .. ".tar.gz",
			name = "spirv-headers-" .. version .. ".tar.gz",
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
				},
			},
		},
	},
})

local src = "SPIRV-Headers-vulkan-sdk-" .. version

function build()
	cmake.configure(src, "build", { "-DCMAKE_INSTALL_SYSCONFDIR=/etc" })
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged header compiles, with the grammar and the pkg-config and
	-- CMake files beside it.
	sh.run([[
		w="$(mktemp -d "$PWD/spirv-headers-test.XXXXXX")"
		printf '#include <spirv/unified1/spirv.h>\nint main(void) { return SpvOpNop; }\n' > "$w/t.c"
		cc -I"$ROOT/usr/include" "$w/t.c" -o "$w/t"
		"$w/t"
		test -f "$ROOT/usr/include/spirv/unified1/spirv.core.grammar.json"
		test -f "$ROOT/usr/share/cmake/SPIRV-Headers/SPIRV-HeadersConfig.cmake"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/share/pkgconfig" SPIRV-Headers
		rm -rf "$w"
	]])
	return true
end
