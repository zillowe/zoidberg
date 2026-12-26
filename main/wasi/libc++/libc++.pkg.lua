-- The LLVM release @core/llvm is built from (bump this recipe with
-- core/llvm, and @main/wasi/libc++abi with it).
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

-- libc++, LLVM's C++ standard library, for WebAssembly (WASI), in the
-- sysroot /usr/share/wasi-sysroot, as Arch Linux's wasi-libc++ builds it:
-- libc++ and libc++abi configured together from LLVM's runtimes (the
-- options of wasi-sdk's wasi-sdk-sysroot.cmake: no exceptions, threads on
-- the -threads target, ABI version 2, shared libraries where the target
-- allows them), with Arch Linux's patches (patches/: LLVM issue 223223,
-- chrono periods; issue 223128, WASI's locale rune table). Both apply to
-- 23.1.8 (checked against the files they change). This recipe installs
-- libc++ (install-cxx); @main/wasi/libc++abi builds the same tree and
-- installs libc++abi, as Arch Linux splits its wasi-libc++ package base.
-- Firefox's RLBox sandbox compiles its C++ libraries against it.
-- Differences from Arch Linux: no wasm32-wasip2 target (as
-- @main/wasi/libc, which has none). The files are WebAssembly, not ELF:
-- nothing is stripped, and none of the host's compiler flags apply.

local targets = { "wasm32-wasi", "wasm32-wasip1", "wasm32-wasip1-threads" }

metadata({
	name = "libc++",
	repo = "main/wasi",
	version = version,
	revision = "1",
	debug = { strip = "none" },
	description = "LLVM C++ standard library (WASI)",
	website = "https://libcxx.llvm.org/",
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
	replaces = { "@main/wasi-libc++<=23.1.8" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	quiet = { "build" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { pacman = "wasi-libc++" },
	},
	tags = { "c++", "library", "webassembly", "wasi" },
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
					-- hardlink, for the duplicate headers
					"zoi:@core/util-linux",
					"zoi:@main/wasi/compiler-rt",
					"zoi:@main/wasi/libc",
				},
			},
		},
	},
	test = {
		required = {
			-- a C++ program links both
			"zoi:@main/wasi/libc++abi",
		},
	},
	runtime = {
		required = {
			"zoi:@main/wasi/compiler-rt",
			"zoi:@main/wasi/libc",
			"zoi:@main/wasi/libc++abi",
		},
	},
})

local src = "llvm-project-" .. version .. ".src"

function prepare()
	once.run("prepared", function()
		-- Arch Linux's patches, and wasi-sdk's CMake platform file.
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
	-- Arch Linux's options, once per target.
	once.run("built", function()
		sh.run(
			[[
			unset CFLAGS CXXFLAGS CPPFLAGS LDFLAGS
			for target in $TARGETS; do
				pic=ON
				extra_cflags="-Wno-deprecated -fno-exceptions --target=$target --sysroot /usr/share/wasi-sysroot"
				case "$target" in
				*threads*)
					pic=OFF
					extra_cflags="$extra_cflags -pthread"
					;;
				esac
				cmake -S "$SRC/runtimes" -B "build-$target" -G Ninja \
					-DCMAKE_AR=/usr/bin/llvm-ar \
					-DCMAKE_ASM_COMPILER=/usr/bin/clang \
					-DCMAKE_BUILD_TYPE=RelWithDebInfo \
					-DCMAKE_CXX_COMPILER=/usr/bin/clang++ \
					-DCMAKE_CXX_COMPILER_WORKS=ON \
					-DCMAKE_CXX_LINKER_DEPFILE_SUPPORTED=OFF \
					-DCMAKE_C_COMPILER=/usr/bin/clang \
					-DCMAKE_C_COMPILER_WORKS=ON \
					-DCMAKE_C_LINKER_DEPFILE_SUPPORTED=OFF \
					-DCMAKE_INSTALL_PREFIX=/usr/share/wasi-sysroot \
					-DCMAKE_RANLIB=/usr/bin/llvm-ranlib \
					-DCMAKE_SYSROOT=/usr/share/wasi-sysroot \
					-DCMAKE_SYSTEM_NAME=WASI \
					-DCMAKE_SYSTEM_PROCESSOR=wasm32 \
					-DCMAKE_SYSTEM_VERSION=1 \
					-DCMAKE_MODULE_PATH="$PWD/$SRC/cmake" \
					-DCMAKE_ASM_COMPILER_TARGET="$target" \
					-DCMAKE_CXX_COMPILER_TARGET="$target" \
					-DCMAKE_C_COMPILER_TARGET="$target" \
					-DCMAKE_INSTALL_INCLUDEDIR="/usr/share/wasi-sysroot/include/$target" \
					-DCMAKE_STAGING_PREFIX=/usr/share/wasi-sysroot \
					-DCMAKE_POSITION_INDEPENDENT_CODE="$pic" \
					-DLIBCXX_ENABLE_THREADS=ON \
					-DLIBCXX_HAS_PTHREAD_API=ON \
					-DLIBCXX_HAS_EXTERNAL_THREAD_API=OFF \
					-DLIBCXX_HAS_WIN32_THREAD_API=OFF \
					-DLLVM_COMPILER_CHECKED=ON \
					-DLIBCXX_ENABLE_SHARED="$pic" \
					-DLIBCXX_ENABLE_EXCEPTIONS=OFF \
					-DLIBCXX_ENABLE_FILESYSTEM=ON \
					-DLIBCXX_ENABLE_ABI_LINKER_SCRIPT=OFF \
					-DLIBCXX_CXX_ABI=libcxxabi \
					-DLIBCXX_HAS_MUSL_LIBC=OFF \
					-DLIBCXX_ABI_VERSION=2 \
					-DLIBCXXABI_ENABLE_EXCEPTIONS=OFF \
					-DLIBCXXABI_ENABLE_SHARED="$pic" \
					-DLIBCXXABI_SILENT_TERMINATE=ON \
					-DLIBCXXABI_ENABLE_THREADS=ON \
					-DLIBCXXABI_HAS_PTHREAD_API=ON \
					-DLIBCXXABI_HAS_EXTERNAL_THREAD_API=OFF \
					-DLIBCXXABI_HAS_WIN32_THREAD_API=OFF \
					-DLIBCXXABI_USE_LLVM_UNWINDER=OFF \
					-DUNIX=ON \
					-DCMAKE_C_FLAGS="$extra_cflags" \
					-DCMAKE_ASM_FLAGS="$extra_cflags" \
					-DCMAKE_CXX_FLAGS="$extra_cflags" \
					-DLIBCXX_LIBDIR_SUFFIX="/$target" \
					-DLIBCXXABI_LIBDIR_SUFFIX="/$target" \
					-DLIBCXX_INCLUDE_TESTS=OFF \
					-DLIBCXX_INCLUDE_BENCHMARKS=OFF \
					-DLLVM_ENABLE_RUNTIMES='libcxx;libcxxabi'
				ninja -C "build-$target"
			done
		]],
			{ SRC = src, TARGETS = table.concat(targets, " ") }
		)
	end)
end

function package()
	sh.run(
		[[
		mkdir -p "$ROOT/usr/share/wasi-sysroot/include/c++/v1"
		for target in $TARGETS; do
			DESTDIR="$ROOT" ninja -C "build-$target" install-cxx
		done
		# As Arch Linux: the identical headers of the targets as hard links.
		hardlink -c "$ROOT/usr/share/wasi-sysroot"
	]],
		{ TARGETS = table.concat(targets, " ") }
	)
	zlicense(src .. "/libcxx/LICENSE.TXT", "LICENSE")
	zlicense(src .. "/libcxx/CREDITS.TXT", "CREDITS")
end

function test()
	-- Each target's headers and libc++.a are staged (libc++.so where the
	-- target is position-independent), and a C++ program using the
	-- standard library and the patched chrono periods compiles and links
	-- into a WebAssembly module, against the installed sysroot with the
	-- staged libc++ over it.
	sh.run(
		[[
		staged="$ROOT/usr/share/wasi-sysroot"
		for target in $TARGETS; do
			test -f "$staged/include/$target/c++/v1/vector"
			test -f "$staged/lib/$target/libc++.a"
		done
		test -f "$staged/lib/wasm32-wasip1/libc++.so"
		w="$(mktemp -d "$PWD/wasi-libcxx-test.XXXXXX")"
		cp -a /usr/share/wasi-sysroot "$w/sysroot"
		cp -a "$staged"/. "$w/sysroot"/
		cat > "$w/t.cpp" <<'EOF'
#include <algorithm>
#include <chrono>
#include <string>
#include <vector>
static_assert(std::chrono::years::period::num == 31556952);
static_assert(std::chrono::months::period::num == 2629746);
int main() {
    std::vector<std::string> v{"zoi", "berg"};
    std::sort(v.begin(), v.end());
    return v.front() == "berg" ? 0 : 1;
}
EOF
		for target in $TARGETS; do
			extra=""
			case "$target" in *threads) extra="-pthread" ;; esac
			clang++ --target="$target" --sysroot="$w/sysroot" $extra -std=c++20 -fno-exceptions -O2 \
				"$w/t.cpp" -o "$w/t-$target.wasm"
			head -c 4 "$w/t-$target.wasm" | od -An -tx1 | tr -d ' \n' | grep -qx '0061736d'
		done
		rm -rf "$w"
	]],
		{ TARGETS = table.concat(targets, " ") }
	)
	return true
end
