local version = ZOI.VERSION or "1.32.0"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash is the one in Fedora's
-- sources file and Gentoo's Manifest. Upstream signs nothing.
local sha512 =
	"47b88f9e16bf1dca7fa64247228922ea5faa926cd9e240e61693a7ebd2531262fc010f2e1bcd3fa328125c662748ec42347e2781bf1c7eac93a03907798630a8"

-- ispc, Intel's compiler for programs that use the CPU's vector units, as
-- Fedora builds it: with GCC and the shared LLVM, for x86 only (Arch Linux
-- adds Arm and Intel GPUs), without its libraries for programs that embed
-- it. Open Image Denoise (@main/openimagedenoise) is built with it. The
-- patch is Fedora's, for flex 2.7.

metadata({
	name = "ispc",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-xlarge-amd64",
			linux = "saas-linux-xlarge-amd64",
		},
		timeout = "3h",
	},
	description = "Compiler for SIMD programming on the CPU",
	website = "https://ispc.github.io/",
	git = "https://github.com/ispc/ispc",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Intel Corporation",
		website = "https://ispc.github.io/",
	},
	bins = { "ispc" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		commands = { "ispc" },
		hints = { dnf = "ispc", pacman = "ispc", apt = "ispc" },
	},
	tags = { "c++", "compiler", "cli", "development" },
	sources = {
		{
			url = "https://github.com/ispc/ispc/archive/v" .. version .. "/ispc-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bison",
					"zoi:@core/cmake",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/gzip",
					"zoi:@core/llvm",
					"zoi:@core/llvm:clang",
					"zoi:@core/m4",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/python",
					"zoi:@core/tar",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					"zoi:@main/onetbb:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/llvm:clang-libs",
			"zoi:@core/llvm:libs",
		},
	},
})

local src = "ispc-" .. version

function prepare()
	sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/flex-2.7.patch"]], { SRC = src })
end

function build()
	cmake.configure(src, "build", {
		-- Upstream's optimisation (-O3); it does not know the type None.
		"-DCMAKE_BUILD_TYPE=Release",
		"-DARM_ENABLED=OFF",
		-- Upstream defaults to Clang, which does not know GCC's flags.
		"-DCMAKE_C_COMPILER=gcc",
		"-DCMAKE_CXX_COMPILER=g++",
		"-DISPC_INCLUDE_EXAMPLES=OFF",
		"-DISPC_INCLUDE_RT=OFF",
		"-DISPC_INCLUDE_TESTS=OFF",
		"-DISPC_INCLUDE_UTILS=OFF",
		"-DISPC_LIBRARY=OFF",
		"-DISPC_LIBRARY_JIT=OFF",
		"-DISPC_STATIC_LINK=OFF",
		"-DXE_ENABLED=OFF",
	})
	-- The built-in functions for 32-bit x86 are compiled with the C
	-- library's headers, which ask for this one; it only lists functions
	-- that are missing, and there is no 32-bit C library to bring it.
	sh.run([[
		mkdir -p stubs/gnu
		touch stubs/gnu/stubs-32.h
		CPATH="$PWD/stubs" cmake --build build -j"$(nproc)"
	]])
end

function package()
	cmake.install("build")

	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- The staged compiler makes a function for three instruction sets.
	sh.run(
		[[
		tmp="$(mktemp -d)"
		cat > "$tmp/add.ispc" <<'ISPC'
export void add(uniform float a[], uniform int n) {
    foreach (i = 0 ... n) a[i] += 1;
}
ISPC
		"$ROOT/usr/bin/ispc" --pic --target=sse4.2-i32x4,avx2-i32x8,avx512skx-x16 -o "$tmp/add.o" -h "$tmp/add.h" "$tmp/add.ispc"
		grep -q 'extern void add' "$tmp/add.h"
		for isa in sse4 avx2 avx512skx; do
			ls "$tmp"/add_"$isa"*.o
		done
		rm -r "$tmp"
		"$ROOT/usr/bin/ispc" --version | grep -qF "$VER"
	]],
		{ VER = version }
	)
	return true
end
