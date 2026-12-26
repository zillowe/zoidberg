local version = ZOI.VERSION or "34"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the wasi-sdk-34 tag, pinned by Fedora's sources file
-- (sha512). Upstream publishes no signature; Arch Linux builds the
-- wasi-sdk-35 tag from git, with no published archive hash.
local sha512 =
	"effe714d3ac75f22780ebe21b5cb7c4240fab72a5b0f1f75ce4cb842d1c60d9a5180ef50ce079d483391360819209e4ecfc22def0fec381d570dd2bdec1011ed"

-- The C library for WebAssembly programs on WASI, in the sysroot
-- /usr/share/wasi-sysroot, as Arch Linux's wasi-libc builds it (CMake, the
-- options of wasi-sdk's wasi-sdk-sysroot.cmake, compiler-rt's builtins
-- from @main/wasi/compiler-rt, dlmalloc, libc.so where the target allows
-- it). Firefox's RLBox sandbox compiles third-party libraries against it.
-- Differences from Arch Linux:
--   * The wasi-sdk-34 release (Fedora's published hash) instead of
--     Arch Linux's wasi-sdk-35 git checkout.
--   * The bindings target is off (BINDINGS_TARGET): the release carries
--     the generated wasip2/wasip3 bindings, and regenerating them (a
--     maintainer task, not part of the build) runs wkg to fetch the WASI
--     WIT packages from a registry. @main/rust/wit-bindgen and
--     @main/rust/wasm-pkg-tools are packaged for that; the build needs
--     neither, and nothing is downloaded. wasm32-wasip2 (as Arch Linux,
--     with -fPIC) links with @main/rust/wasm-component-ld.
-- The files are WebAssembly, not ELF: nothing is stripped, and none of the
-- host's compiler flags apply (Arch Linux's !buildflags).

local targets = { "wasm32-wasi", "wasm32-wasip1", "wasm32-wasip1-threads", "wasm32-wasip2" }

metadata({
	name = "libc",
	repo = "main/wasi",
	version = version,
	revision = "2",
	debug = { strip = "none" },
	description = "WASI libc implementation for WebAssembly",
	website = "https://github.com/WebAssembly/wasi-libc",
	git = "https://github.com/WebAssembly/wasi-libc",
	license = "Apache-2.0 WITH LLVM-exception AND Apache-2.0 AND MIT AND BSD-2-Clause AND CC0-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The WebAssembly Community Group",
		website = "https://github.com/WebAssembly/wasi-libc",
	},
	replaces = { "@main/wasi-libc<=34" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	quiet = { "build" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "wasi-libc-devel", pacman = "wasi-libc" },
	},
	tags = { "c", "library", "libc", "webassembly", "wasi" },
	sources = {
		{
			url = "https://github.com/WebAssembly/wasi-libc/archive/refs/tags/wasi-sdk-" .. version .. ".tar.gz",
			name = "wasi-libc-wasi-sdk-" .. version .. ".tar.gz",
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
					"zoi:@core/llvm",
					"zoi:@core/llvm:clang",
					"zoi:@core/llvm:lld",
					"zoi:@core/ninja",
					"zoi:@core/python",
					-- hardlink, for the duplicate headers
					"zoi:@core/util-linux",
					-- the linker of the wasm32-wasip2 target
					"zoi:@main/rust/wasm-component-ld",
					-- the builtins libc.so links
					"zoi:@main/wasi/compiler-rt",
				},
			},
		},
	},
})

local src = "wasi-libc-wasi-sdk-" .. version

function build()
	-- Arch Linux's options, once per target.
	once.run("built", function()
		sh.run(
			[[
			unset CFLAGS CXXFLAGS CPPFLAGS LDFLAGS
			resource_dir="$(clang --print-resource-dir)"
			for target in $TARGETS; do
				extra_cflags="-Wno-deprecated -fno-exceptions"
				case "$target" in *p[23]*) extra_cflags="$extra_cflags -fPIC" ;; esac
				builtins="$resource_dir/lib/${target/wasm32/wasm32-unknown}/libclang_rt.builtins.a"
				test -f "$builtins"
				cmake -S "$SRC" -B "build-$target" -G Ninja \
					-DCMAKE_AR=/usr/bin/llvm-ar \
					-DCMAKE_ASM_COMPILER=/usr/bin/clang \
					-DCMAKE_BUILD_TYPE=RelWithDebInfo \
					-DCMAKE_C_COMPILER=/usr/bin/clang \
					-DCMAKE_C_COMPILER_WORKS=ON \
					-DCMAKE_C_LINKER_DEPFILE_SUPPORTED=OFF \
					-DCMAKE_INSTALL_PREFIX=/usr/share/wasi-sysroot \
					-DCMAKE_RANLIB=/usr/bin/llvm-ranlib \
					-DCMAKE_SYSROOT=/usr/share/wasi-sysroot \
					-DCMAKE_SYSTEM_NAME=WASI \
					-DCMAKE_SYSTEM_PROCESSOR=wasm32 \
					-DCMAKE_SYSTEM_VERSION=1 \
					-DTARGET_TRIPLE="$target" \
					-DCMAKE_C_FLAGS="$extra_cflags" \
					-DCMAKE_ASM_FLAGS="$extra_cflags" \
					-DBUILTINS_LIB="$builtins" \
					-DBINDINGS_TARGET=OFF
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
		for target in $TARGETS; do
			DESTDIR="$ROOT" ninja -C "build-$target" install
		done
		# As Arch Linux: the identical headers of the targets as hard links.
		hardlink -c "$ROOT/usr/share/wasi-sysroot"
	]],
		{ TARGETS = table.concat(targets, " ") }
	)
	for _, f in ipairs({ "LICENSE", "LICENSE-APACHE", "LICENSE-APACHE-LLVM", "LICENSE-MIT" }) do
		zlicense(src .. "/" .. f, f)
	end
	zlicense(src .. "/libc-bottom-half/cloudlibc/LICENSE", "LICENSE-cloudlibc")
end

function test()
	-- Each target's headers and libc.a are staged (libc.so where the
	-- target has one), and a C program compiles and links against the
	-- staged sysroot into a WebAssembly module, for wasm32-wasip2 into a
	-- component through wasm-component-ld (no WASI runtime is packaged to
	-- run them).
	sh.run(
		[[
		sys="$ROOT/usr/share/wasi-sysroot"
		for target in $TARGETS; do
			test -f "$sys/include/$target/stdio.h"
			test -f "$sys/lib/$target/libc.a"
			test -f "$sys/lib/$target/crt1.o"
		done
		test -f "$sys/lib/wasm32-wasip1/libc.so"
		test -f "$sys/lib/wasm32-wasip2/libc.so"
		test -f "$sys/include/wasm32-wasip2/wasi/__generated_wasip2.h"
		w="$(mktemp -d "$PWD/wasi-libc-test.XXXXXX")"
		printf '#include <stdio.h>\n#include <string.h>\nint main(void) { char b[8]; snprintf(b, sizeof b, "%%d", 34); puts(b); return strcmp(b, "34"); }\n' > "$w/t.c"
		for target in $TARGETS; do
			extra=""
			case "$target" in *threads) extra="-pthread" ;; esac
			clang --target="$target" --sysroot="$sys" $extra -O2 "$w/t.c" -o "$w/t-$target.wasm"
			case "$target" in
			*p2) magic='0061736d0d000100' ;; # a component
			*) magic='0061736d01000000' ;; # a core module
			esac
			head -c 8 "$w/t-$target.wasm" | od -An -tx1 | tr -d ' \n' | grep -qx "$magic"
		done
		rm -rf "$w"
	]],
		{ TARGETS = table.concat(targets, " ") }
	)
	return true
end
