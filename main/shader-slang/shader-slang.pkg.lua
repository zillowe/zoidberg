local version = ZOI.VERSION or "2026.22.1"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Slang's release tags need git submodules (cmark-gfm, Lua, unordered_dense,
-- fast_float and more), which GitHub's tag archive leaves out and for which
-- no one publishes hashes (Arch Linux fetches two of them from git, one
-- unpinned). This is Gentoo's source tarball of the v2026.22.1 tag with its
-- submodules ("same as upstream except for including git submodules", from
-- Gentoo's distfiles), pinned by the sha512 in Gentoo's Manifest. Upstream
-- signs neither.
local sha512 =
	"8c9bc6624412bf168486381f416e2d8437b8f766fa82194d22817f7218f6ef6110d63fb07bfe6c5ab91f26b9f9ffa9f66d7f53f3f8c6dc24f0a033251891628e"

-- Slang, the shading language and its compiler slangc (kitty compiles its
-- shaders with it at build time, and its custom shaders at run time),
-- built as Arch Linux and Gentoo build it with CMake: on the system
-- glslang, SPIRV-Tools, SPIRV-Headers, Vulkan headers, LZ4 and miniz (the
-- other submodules bundled), with Gentoo's patch for the system glslang's
-- include path (patches/). Left off as in both: the LLVM back end (it
-- downloads a prebuilt slang-llvm), the slang-rhi and gfx graphics layers,
-- CUDA, OptiX, DXIL, Aftermath, examples and upstream's tests (they need a
-- submodule fetching more and a GPU). The headers go to
-- /usr/include/shader-slang (as both), clear of S-Lang's slang.h
-- (core/slang). Upstream's tests are off, so test() compiles shaders with
-- the staged slangc and validates the SPIR-V.
-- Split into main (slangc, slangd, the libraries and standard modules) and
-- dev (headers, the unversioned .so links, pkg-config and CMake files).

metadata({
	name = "shader-slang",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Shading language and compiler that makes it easier to work with shaders",
	website = "https://shader-slang.org/",
	git = "https://github.com/shader-slang/slang",
	license = "Apache-2.0 WITH LLVM-exception",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Slang authors (Khronos Group, NVIDIA and contributors)",
		website = "https://shader-slang.org/",
	},
	-- main: slangc, slangd, libslang-compiler and its modules
	-- dev: the headers, .so links, pkg-config and CMake files
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "slangc" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- A large C++ code base on every core.
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "5h",
	},
	types = { "source" },
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "slangc" },
			hints = { pacman = "shader-slang" },
		},
	},
	tags = { "c++", "compiler", "shaders", "graphics", "vulkan", "spir-v" },
	sources = {
		{
			url = "https://distfiles.gentoo.org/pub/dev/ionen@gentoo.org/shader-slang-" .. version .. ".tar.xz",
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
					"zoi:@core/lz4",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/spirv-headers",
					"zoi:@core/spirv-tools",
					"zoi:@core/vulkan-headers",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/miniz:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/glslang",
					"zoi:@core/lz4",
					"zoi:@core/spirv-tools",
					"zoi:@main/miniz",
				},
			},
			dev = {
				required = {
					"zoi:@main/shader-slang",
				},
			},
		},
	},
})

local src = "shader-slang-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/system-glslang.patch"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		-- Arch Linux's and Gentoo's options.
		sh.run(
			[[
			cmake -S "$SRC" -B build -G Ninja \
				-DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_BUILD_TYPE=None \
				-DCMAKE_INSTALL_INCLUDEDIR=include/shader-slang \
				-DSLANG_VERSION_NUMERIC="$VER" -DSLANG_VERSION_FULL="$VER" \
				-DSLANG_ENABLE_PCH=OFF \
				-DSLANG_ENABLE_RELEASE_DEBUG_INFO=OFF -DSLANG_ENABLE_SPLIT_DEBUG_INFO=OFF \
				-DSLANG_ENABLE_SLANG_GLSLANG=ON \
				-DSLANG_USE_SYSTEM_GLSLANG=ON -DSLANG_USE_SYSTEM_LZ4=ON -DSLANG_USE_SYSTEM_MINIZ=ON \
				-DSLANG_USE_SYSTEM_SPIRV_HEADERS=ON -DSLANG_USE_SYSTEM_SPIRV_TOOLS=ON \
				-DSLANG_USE_SYSTEM_VULKAN_HEADERS=ON \
				-DSLANG_SLANG_LLVM_FLAVOR=DISABLE -DSLANG_ENABLE_SLANG_PROXY=OFF \
				-DSLANG_ENABLE_AFTERMATH=OFF -DSLANG_ENABLE_CUDA=OFF -DSLANG_ENABLE_DXIL=OFF \
				-DSLANG_ENABLE_EXAMPLES=OFF -DSLANG_ENABLE_GFX=OFF -DSLANG_ENABLE_OPTIX=OFF \
				-DSLANG_ENABLE_SLANG_RHI=OFF -DSLANG_ENABLE_TESTS=OFF \
				-Wno-dev
			cmake --build build -j"$(nproc)"
		]],
			{ SRC = src, VER = version }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[DESTDIR="$ROOT" cmake --install build]])
	-- dev: the headers, build files and the unversioned links to the
	-- libraries; main: everything else.
	local scripts = {
		main = [[
			rm -r "$ROOT/usr/include" "$ROOT/usr/lib/cmake"
			rm -rf "$ROOT/usr/lib/pkgconfig"
			find "$ROOT/usr/lib" -maxdepth 1 -type l -name '*.so' -delete
		]],
		dev = [[
			keep="$(mktemp -d)"
			mkdir -p "$keep/usr/lib"
			mv "$ROOT/usr/include" "$keep/usr/"
			mv "$ROOT/usr/lib/cmake" "$keep/usr/lib/"
			if [ -d "$ROOT/usr/lib/pkgconfig" ]; then mv "$ROOT/usr/lib/pkgconfig" "$keep/usr/lib/"; fi
			find "$ROOT/usr/lib" -maxdepth 1 -type l -name '*.so' -exec mv {} "$keep/usr/lib/" \;
			find "$ROOT" -mindepth 1 -maxdepth 1 -exec rm -r {} +
			cp -a "$keep"/. "$ROOT"/ && rm -r "$keep"
		]],
	}
	sh.run(scripts[sub])

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged slangc compiles a compute shader to SPIR-V (through
		-- the system SPIRV-Tools, which validates it) and to GLSL, as
		-- kitty's shader build does.
		main = [=[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			S="$ROOT/usr/bin/slangc"
			T="$(mktemp -d "$PWD/slang-test.XXXXXX")"
			"$S" -version 2>&1 | grep -qF "$VER"
			cat > "$T/t.slang" <<'EOF'
RWStructuredBuffer<float> result;
[shader("compute")]
[numthreads(1, 1, 1)]
void main(uint3 id : SV_DispatchThreadID)
{
    result[id.x] = 40.0 + 2.0;
}
EOF
			"$S" "$T/t.slang" -target spirv -profile glsl_450 -entry main -o "$T/t.spv"
			spirv-val "$T/t.spv"
			"$S" "$T/t.slang" -target glsl -entry main -o "$T/t.glsl"
			grep -q 'void main' "$T/t.glsl"
			rm -rf "$T"
		]=],
		dev = [[
			test -f "$ROOT/usr/include/shader-slang/slang.h"
			ls "$ROOT"/usr/lib/cmake/*/ >/dev/null
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
