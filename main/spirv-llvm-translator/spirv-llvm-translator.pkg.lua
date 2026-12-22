local version = ZOI.VERSION or "23.1.1"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the v23.1.1 tag, pinned by hash; it matches Alpine
-- Linux's APKBUILD (sha512). Upstream publishes no signature. Arch Linux
-- builds a later point release (23.1.4) from git, for which no tarball hash
-- is published.
local sha512 =
	"fe2de5bfaffa95d20b81a15a11e6fdf6f7f190eebb4d6991cc36cd4670235d427e764437adbb5e572e5522cdfe8f0281a38e2fa088d9cadfc01f92cc844bba69"

-- As Arch Linux: the shared LLVMSPIRVLib and llvm-spirv, for the LLVM major
-- version of @core/llvm (the translator's major version must match it),
-- with SPIR-V disassembly through SPIRV-Tools and upstream's lit tests.
-- SPIR-V's headers are @core/spirv-headers (as Alpine Linux and Gentoo
-- build it) instead of the commit Arch Linux checks out.

metadata({
	name = "spirv-llvm-translator",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "LLVM <-> SPIR-V converter for compilers targeting SPIR-V",
	website = "https://github.com/KhronosGroup/SPIRV-LLVM-Translator",
	git = "https://github.com/KhronosGroup/SPIRV-LLVM-Translator",
	license = "NCSA",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Khronos Group",
		website = "https://www.khronos.org/",
	},
	bins = { "llvm-spirv" },
	provides = { "libLLVMSPIRVLib.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "llvm-spirv" },
		hints = { dnf = "spirv-llvm-translator", pacman = "spirv-llvm-translator" },
	},
	tags = { "c++", "library", "cli", "llvm", "spirv", "opencl" },
	sources = {
		{
			url = "https://github.com/KhronosGroup/SPIRV-LLVM-Translator/archive/v"
				.. version
				.. "/SPIRV-LLVM-Translator-"
				.. version
				.. ".tar.gz",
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
					"zoi:@core/llvm",
					"zoi:@core/llvm:libs",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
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
			"zoi:@core/llvm:libs",
			"zoi:@core/spirv-tools",
		},
	},
	test = {
		required = {
			"zoi:@core/llvm:clang",
			"zoi:@core/llvm:lit",
			"zoi:@core/python",
		},
	},
})

local src = "SPIRV-LLVM-Translator-" .. version

function build()
	cmake.configure(src, "build", {
		"-DCMAKE_BUILD_TYPE=Release",
		"-DCMAKE_INSTALL_SYSCONFDIR=/etc",
		"-DCMAKE_POSITION_INDEPENDENT_CODE=ON",
		"-DCMAKE_SKIP_RPATH=ON",
		"-DBUILD_SHARED_LIBS=ON",
		"-DLLVM_CONFIG=llvm-config",
		"-DLLVM_EXTERNAL_LIT=/usr/bin/lit",
		"-DLLVM_EXTERNAL_SPIRV_HEADERS_SOURCE_DIR=/usr",
		"-DLLVM_LIBDIR_SUFFIX=",
		"-DLLVM_SPIRV_ENABLE_LIBSPIRV_DIS=ON",
		"-DLLVM_SPIRV_INCLUDE_TESTS=ON",
		"-Wno-dev",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE.TXT")
end

function test()
	-- Upstream's lit tests (as Arch Linux's check()), then the staged
	-- llvm-spirv turns clang's bitcode of an OpenCL kernel into SPIR-V and
	-- back.
	sh.run([[
		cmake --build build --target test
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		w="$(mktemp -d "$PWD/spirv-llvm-translator-test.XXXXXX")"
		printf 'kernel void add(global int *a) { a[get_global_id(0)] += 1; }\n' > "$w/t.cl"
		clang -cc1 -triple spir64-unknown-unknown -cl-std=CL2.0 -finclude-default-header -emit-llvm-bc "$w/t.cl" -o "$w/t.bc"
		"$ROOT/usr/bin/llvm-spirv" "$w/t.bc" -o "$w/t.spv"
		spirv-val "$w/t.spv"
		"$ROOT/usr/bin/llvm-spirv" -r "$w/t.spv" -o "$w/r.bc"
		llvm-dis "$w/r.bc" -o - | grep -q 'define spir_kernel void @add'
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" LLVMSPIRVLib
		rm -rf "$w"
	]])
	return true
end
