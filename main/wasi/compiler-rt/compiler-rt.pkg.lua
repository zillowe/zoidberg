-- The LLVM release @core/llvm is built from: the builtins go into that
-- Clang's resource directory, so both move together (bump this recipe
-- with core/llvm).
local version = ZOI.VERSION or "23.1.8"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The same tarball as @core/llvm, with the same hash (Gentoo's Manifest)
-- and signature check: LLVM's release managers, as Arch Linux lists them
-- (the committed keys are core/llvm's). Arch Linux also lists Tom
-- Stellard's key, whose SHA-1 bindings Zoi's verifier rejects.
local sha512 =
	"373ab6cede3e9a41aed94eb49fb67ab9baf7d800ef911a78a71e81bad8baffa17f1606f3f7acacf9f2bf3d0a977d04b999530e8124527757e22356953be9ecbe"
local signing_keys = {
	"D574BD5D1D0E98895E3BF90044F2485E45D59042", -- Tobias Hieta
	"FFB3368980F3E6BB5737145A316C56D064CACBA5", -- Douglas Yung
	"71046D1E9C6656BDD61171873E83BABF4A4F9E85", -- Cullen Rhodes
}
local major = version:match("^(%d+)")

-- compiler-rt's builtins for WebAssembly (WASI), as Arch Linux's
-- wasi-compiler-rt builds them: for wasm32-wasip1 and wasm32-wasip1-threads,
-- installed into Clang's resource directory (/usr/lib/clang/<major>), with
-- Arch Linux's links for wasm32-wasi and wasm32-wasip2, and Arch Linux's
-- patch (patches/, LLVM issue 223223; it only touches libc++'s chrono
-- header, which this build does not use, and is kept as Arch Linux applies
-- it; it applies to 23.1.8, checked against the files it changes). Linking
-- for WASI needs them: @main/wasi/libc's libc.so, @main/wasi/libc++, and
-- Firefox's sandboxed libraries (RLBox). The files are WebAssembly, not
-- ELF: nothing is stripped (Arch Linux's !buildflags: none of the host's
-- compiler flags apply).
--
-- Build cycle: @main/wasi/libc builds against these builtins, and this
-- package depends on wasi-libc at run time (as Arch Linux's), so
-- installing it to build wasi-libc would need wasi-libc.

-- First build: while true, the package goes without its runtime
-- dependency on @main/wasi/libc (see the build cycle above; the build
-- itself does not use it). The dependencies only the full build has are
-- wrapped in full_build_only(...), last in their lists. Set false after
-- the first publish (history rewrite second pass).
local first_build = false

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

metadata({
	name = "compiler-rt",
	repo = "main/wasi",
	version = version,
	revision = "2",
	debug = { strip = "none" },
	description = "Compiler runtime libraries for clang (WASI)",
	website = "https://compiler-rt.llvm.org/",
	git = "https://github.com/llvm/llvm-project",
	license = "Apache-2.0 WITH LLVM-exception",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The LLVM Project",
		website = "https://llvm.org/",
	},
	replaces = { "@main/wasi-compiler-rt<=23.1.8" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	quiet = { "build" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { pacman = "wasi-compiler-rt" },
	},
	tags = { "c", "library", "compiler", "webassembly", "wasi" },
	sources = {
		{
			url = "https://github.com/llvm/llvm-project/releases/download/llvmorg-"
				.. version
				.. "/llvm-project-"
				.. version
				.. ".src.tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/llvm",
					"zoi:@core/llvm:clang",
					"zoi:@core/llvm:lld",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		required = {
			-- its resource directory, /usr/lib/clang/<major>
			"zoi:@core/llvm:clang",
			full_build_only("zoi:@main/wasi/libc"),
		},
	},
})

local src = "llvm-project-" .. version .. ".src"

function prepare()
	once.run("prepared", function()
		-- Arch Linux's patch, and wasi-sdk's CMake platform file.
		sh.run(
			[[
			cd "$SRC"
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -Np1 -i "$p"
			done
			mkdir -p cmake/Platform
			echo 'set(WASI 1)' > cmake/Platform/WASI.cmake
		]],
			{ SRC = src }
		)
	end)
end

function build()
	-- Arch Linux's options (from wasi-sdk's wasi-sdk-sysroot.cmake), once
	-- per target.
	once.run("built", function()
		sh.run(
			[[
			unset CFLAGS CXXFLAGS CPPFLAGS LDFLAGS
			resource_dir="$(clang --print-resource-dir)"
			for target in wasm32-wasip1 wasm32-wasip1-threads; do
				cmake -S "$SRC/compiler-rt" -B "build-$target" -G Ninja \
					-DCMAKE_AR=/usr/bin/llvm-ar \
					-DCMAKE_ASM_COMPILER=/usr/bin/clang \
					-DCMAKE_BUILD_TYPE=RelWithDebInfo \
					-DCMAKE_CXX_COMPILER=/usr/bin/clang++ \
					-DCMAKE_CXX_COMPILER_WORKS=ON \
					-DCMAKE_CXX_FLAGS=-fno-exceptions \
					-DCMAKE_CXX_LINKER_DEPFILE_SUPPORTED=OFF \
					-DCMAKE_C_COMPILER=/usr/bin/clang \
					-DCMAKE_C_COMPILER_WORKS=ON \
					-DCMAKE_C_FLAGS=-fno-exceptions \
					-DCMAKE_C_LINKER_DEPFILE_SUPPORTED=OFF \
					-DCMAKE_INSTALL_PREFIX=/usr \
					-DCMAKE_RANLIB=/usr/bin/llvm-ranlib \
					-DCMAKE_SYSROOT=/usr/share/wasi-sysroot \
					-DCMAKE_SYSTEM_NAME=WASI \
					-DCMAKE_SYSTEM_PROCESSOR=wasm32 \
					-DCMAKE_SYSTEM_VERSION=1 \
					-DCMAKE_MODULE_PATH="$PWD/$SRC/cmake" \
					-DCOMPILER_RT_BAREMETAL_BUILD=ON \
					-DCOMPILER_RT_BUILD_CTX_PROFILE=OFF \
					-DCOMPILER_RT_BUILD_GWP_ASAN=OFF \
					-DCOMPILER_RT_BUILD_LIBFUZZER=OFF \
					-DCOMPILER_RT_BUILD_MEMPROF=OFF \
					-DCOMPILER_RT_BUILD_ORC=OFF \
					-DCOMPILER_RT_BUILD_PROFILE=OFF \
					-DCOMPILER_RT_BUILD_SANITIZERS=OFF \
					-DCOMPILER_RT_BUILD_XRAY=OFF \
					-DCOMPILER_RT_DEFAULT_TARGET_ONLY=ON \
					-DCOMPILER_RT_HAS_FPIC_FLAG=OFF \
					-DCOMPILER_RT_INCLUDE_TESTS=OFF \
					-DCOMPILER_RT_INSTALL_PATH="$resource_dir" \
					-DLLVM_ENABLE_PER_TARGET_RUNTIME_DIR=ON \
					-DCMAKE_ASM_COMPILER_TARGET="$target" \
					-DCMAKE_CXX_COMPILER_TARGET="$target" \
					-DCMAKE_C_COMPILER_TARGET="$target"
				ninja -C "build-$target"
			done
		]],
			{ SRC = src }
		)
	end)
end

function package()
	sh.run(
		[[
		for target in wasm32-wasip1 wasm32-wasip1-threads; do
			DESTDIR="$ROOT" ninja -C "build-$target" install
		done
		# As Arch Linux: the wasip1 builtins also serve wasm32-wasi and
		# wasm32-wasip2.
		cd "$ROOT$(clang --print-resource-dir)/lib"
		test -f wasm32-unknown-wasip1/libclang_rt.builtins.a
		ln -s wasm32-unknown-wasip1 wasm32-unknown-wasi
		ln -s wasm32-unknown-wasip1 wasm32-unknown-wasip2
	]]
	)
	zlicense(src .. "/compiler-rt/LICENSE.TXT", "LICENSE")
end

function test()
	-- The builtins are in the resource directory of the system's Clang
	-- (this LLVM release), are WebAssembly archives, and carry the
	-- 128-bit integer helpers Clang calls.
	sh.run(
		[[
		res="$(clang --print-resource-dir)"
		case "$res" in */clang/"$MAJOR") ;; *) echo "clang is not LLVM $MAJOR: $res" >&2; exit 1 ;; esac
		for t in wasip1 wasip1-threads wasi wasip2; do
			lib="$ROOT$res/lib/wasm32-unknown-$t/libclang_rt.builtins.a"
			test -f "$lib"
			llvm-nm "$lib" 2>/dev/null | grep -q ' T __multi3$'
		done
		llvm-objdump -a "$ROOT$res/lib/wasm32-unknown-wasip1/libclang_rt.builtins.a" | grep -q 'file format wasm'
	]],
		{ MAJOR = major }
	)
	return true
end
