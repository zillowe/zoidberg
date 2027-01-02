local version = ZOI.VERSION or "23.1.8"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash is from Gentoo's Manifest (Alpine had not packaged this release
-- yet). The release is also signed; Zoi checks the signature.
local sha512 =
	"373ab6cede3e9a41aed94eb49fb67ab9baf7d800ef911a78a71e81bad8baffa17f1606f3f7acacf9f2bf3d0a977d04b999530e8124527757e22356953be9ecbe"
-- LLVM's release managers, who take turns signing releases; listed as
-- valid keys by Arch Linux (23.1.8 is Tobias Hieta's). Arch also lists Tom
-- Stellard's key (474E22316ABF4785A88C6E8EA2C794A986419D8A), whose subkeys
-- are bound with SHA-1, which Zoi's verifier rejects; a release he signs
-- needs its hash pinned without a signature check.
local signing_keys = {
	"D574BD5D1D0E98895E3BF90044F2485E45D59042", -- Tobias Hieta
	"FFB3368980F3E6BB5737145A316C56D064CACBA5", -- Douglas Yung
	"71046D1E9C6656BDD61171873E83BABF4A4F9E85", -- Cullen Rhodes
}
local major = version:match("^(%d+)")

metadata({
	name = "llvm",
	repo = "core",
	version = version,
	revision = "4",
	-- No link-time optimisation, as Arch Linux (options=(!lto)).
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	description = "Compiler infrastructure",
	website = "https://llvm.org/",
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
	bins = {
		"FileCheck",
		"llc",
		"lli",
		"llvm-ar",
		"llvm-config",
		"llvm-nm",
		"llvm-objcopy",
		"llvm-objdump",
		"llvm-profdata",
		"llvm-ranlib",
		"llvm-readelf",
		"llvm-strip",
		"llvm-symbolizer",
		"opt",
	},
	-- Of the clang sub-package: GCC (priority 100) stays the default where it
	-- is installed.
	alternatives = {
		{ name = "cc", path = "${usrroot}/usr/bin/clang", link = "${usrroot}/usr/bin/cc", priority = 50 },
		{ name = "c++", path = "${usrroot}/usr/bin/clang++", link = "${usrroot}/usr/bin/c++", priority = 50 },
	},
	sub_bins = {
		libs = {},
		lit = { "lit" },
		clang = { "clang", "clang++", "clang-cpp", "clang-format", "clang-tidy", "clangd" },
		["clang-libs"] = {},
		["compiler-rt"] = {},
		lld = { "ld.lld", "ld64.lld", "lld", "lld-link", "wasm-ld" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-xlarge-amd64",
			linux = "saas-linux-xlarge-amd64",
		},
	},
	types = { "source" },
	quiet = { "build" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "llvm-ar" },
			hints = { dnf = "llvm", pacman = "llvm" },
		},
		libs = {
			libs = { "libLLVM.so.23.1", "libLTO.so.23.1", "libRemarks.so.23.1" },
			hints = { dnf = "llvm-libs" },
		},
		lit = {
			commands = { "lit" },
			hints = { dnf = "python3-lit" },
		},
		clang = {
			commands = { "clang" },
			hints = { dnf = "clang" },
		},
		["clang-libs"] = {
			libs = { "libclang-cpp.so.23.1", "libclang.so.23.1" },
			hints = { dnf = "clang-libs" },
		},
		lld = {
			libs = {
				"liblldCOFF.so.23.1",
				"liblldCommon.so.23.1",
				"liblldELF.so.23.1",
				"liblldMachO.so.23.1",
				"liblldMinGW.so.23.1",
				"liblldWasm.so.23.1",
			},
			hints = { dnf = "lld-libs" },
		},
	},
	-- Arch Linux's split of LLVM: llvm (tools, headers), llvm-libs
	-- (libLLVM), llvm-lit, clang (with clang-tools-extra), clang-libs
	-- (libclang, the resource headers), compiler-rt and lld. Arch's lldb,
	-- polly, llvm-bolt, openmp, offload, libc++ and WASI and GPU runtimes
	-- are not built. Dependents: clang is used by systemd (BPF programs),
	-- rust, rust-bindgen, linux-tools, limine, zoi, tree-sitter, doxygen,
	-- python/cryptography and thin-provisioning-tools; libs by rust,
	-- linux-tools and doxygen; lld by rust, limine and python/cryptography;
	-- compiler-rt by rust; clang-libs by doxygen.
	--
	-- Arch builds LLVM twice (a clang stage 1, then the packages with clang,
	-- PGO and ThinLTO); this is one GCC build, hence without Arch's
	-- llvm-libstdcxx-export-compat patch, which only matters for the clang
	-- build.
	sub_packages = { "main", "libs", "lit", "clang", "clang-libs", "compiler-rt", "lld" },
	main_subs = { "main" },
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
	sub_provides = {
		libs = { "libLLVM.so", "libLTO.so", "libRemarks.so" },
		["clang-libs"] = { "libclang.so", "libclang-cpp.so" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					-- debuginfod support (LLVM_ENABLE_CURL)
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libedit",
					"zoi:@core/elfutils:libelf",
					"zoi:@core/libffi",
					"zoi:@core/libxml2",
					"zoi:@core/ncurses",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/myst-parser",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/sphinx",
					"zoi:@core/python/wheel",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/llvm:libs",
					"zoi:@core/llvm:lit",
					"zoi:@core/perl",
				},
			},
			libs = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libedit",
					"zoi:@core/libffi",
					"zoi:@core/libxml2",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
			lit = {
				required = {
					"zoi:@core/python",
				},
			},
			clang = {
				required = {
					-- The linker, GCC's start files and libgcc, and libstdc++
					-- with its headers. Not the GCC compiler, so that Clang
					-- can be the only one.
					"zoi:@core/binutils",
					"zoi:@core/gcc:dev",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libxml2",
					"zoi:@core/llvm",
					"zoi:@core/llvm:clang-libs",
					"zoi:@core/llvm:compiler-rt",
					"zoi:@core/llvm:libs",
				},
				optional = {
					"zoi:@core/python:for scan-view and git-clang-format",
				},
			},
			["clang-libs"] = {
				required = {
					"zoi:@core/llvm:libs",
				},
				optional = {
					"zoi:@core/python:for the libclang Python bindings",
				},
			},
			["compiler-rt"] = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
				},
			},
			lld = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/llvm:libs",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
})

local src = "llvm-project-" .. version .. ".src"

function prepare()
	-- As Arch Linux: clang's stack protector on by default and its ArmPL
	-- driver revert; the bundled Findzstd.cmake removed so the system zstd
	-- is found; and lld's shared libraries.
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -Np1 -i "$p"
			done
			rm llvm/cmake/modules/Findzstd.cmake
			sed -i 's/^  if(ARG_SHARED)$/  if(ARG_SHARED OR LLD_BUILD_SHARED)/' lld/cmake/modules/AddLLD.cmake
		]],
			{ SRC = src }
		)
	end)
end

-- The install targets for each part, chosen as Arch Linux's
-- _llvm_components, _clang_components and _lld_components choose them.
local components = [[
targets() {
	ninja -C build -t targets | grep -Po 'install-\K.*(?=-stripped:)'
}
llvm_components() {
	targets | while read -r t; do
		case $t in
			llvm-libraries | clang-libraries | distribution) continue ;;
			LLVM | LLVMgold | LLVMDemangle | LLVMSupport | LLVMTableGen) ;;
			LLVMDebuginfod | LLVMHTTP | LLVMTestingAnnotations | LLVMTestingSupport) ;;
			LLVM*) continue ;;
			llvm-exegesis) continue ;;
			llvm_gtest* | gtest*) continue ;;
			clang* | findAllSymbols) continue ;;
			libclang | libclang-headers | libclang-python-bindings | c-index-test | scan-build | scan-build-py | scan-view | bash-autocomplete) continue ;;
			offload-arch | amdgpu-arch | nvptx-arch | diagtool | hmaptool | modularize | pp-trace | find-all-symbols | docs-clang-man | docs-clang-tools-man | *-resource-headers) continue ;;
			lld* | ld.lld | ld64.lld | wasm-ld) continue ;;
			compiler-rt | builtins | runtimes) continue ;;
		esac
		echo "$t"
	done
}
clang_components() {
	targets | while read -r t; do
		case $t in
			llvm-libraries | clang-libraries | distribution) continue ;;
			clang | clangd | clang-*) ;;
			scan-build | scan-build-py | bash-autocomplete) ;;
			libclang | libclang-headers | libclang-python-bindings | c-index-test | scan-view) ;;
			offload-arch | amdgpu-arch | nvptx-arch | diagtool | hmaptool | modularize | pp-trace | find-all-symbols | docs-clang-man | docs-clang-tools-man) ;;
			*-resource-headers) ;;
			*) continue ;;
		esac
		echo "$t"
	done
}
lld_components() {
	targets | while read -r t; do
		case $t in
			lld*) echo "$t" ;;
		esac
	done
}
install_parts() {
	for t in $("$1"); do
		DESTDIR="$2" ninja -C build "install-$t"
	done
}
]]

function build()
	-- Arch Linux's options for the projects built here. The lit test suites
	-- are configured (LLVM_INCLUDE_TESTS) for test(), but the unit tests are
	-- not built (LLVM_BUILD_TESTS off) and nothing test-related is installed.
	once.run("built", function()
		sh.run(
			components .. [[
			cd "$SRC"
			CFLAGS="${CFLAGS/-g /-g1 }"
			CXXFLAGS="${CXXFLAGS/-g /-g1 }"
			cmake -S llvm -B build -G Ninja \
				-DCMAKE_BUILD_TYPE=Release \
				-DCMAKE_INSTALL_DOCDIR=share/doc \
				-DCMAKE_INSTALL_PREFIX=/usr \
				-DCMAKE_SKIP_INSTALL_RPATH=ON \
				-DLLVM_BINUTILS_INCDIR=/usr/include \
				-DLLVM_BUILD_LLVM_DYLIB=ON \
				-DLLVM_LINK_LLVM_DYLIB=ON \
				-DLLVM_BUILD_TESTS=OFF \
				-DLLVM_INCLUDE_TESTS=ON \
				-DLLVM_INCLUDE_BENCHMARKS=OFF \
				-DLLVM_ENABLE_BINDINGS=OFF \
				-DLLVM_ENABLE_CURL=ON \
				-DLLVM_ENABLE_FFI=ON \
				-DLLVM_ENABLE_RTTI=ON \
				-DLLVM_ENABLE_PROJECTS='clang;clang-tools-extra;lld' \
				-DLLVM_ENABLE_RUNTIMES='compiler-rt' \
				-DLLVM_BUILD_DOCS=ON \
				-DLLVM_ENABLE_SPHINX=ON \
				-DSPHINX_OUTPUT_HTML=OFF \
				-DSPHINX_OUTPUT_MAN=ON \
				-DSPHINX_WARNINGS_AS_ERRORS=OFF \
				-DLLVM_EXTERNAL_CLANG_TOOLS_EXTRA_SOURCE_DIR="$PWD/clang-tools-extra" \
				-DLLVM_HOST_TRIPLE=x86_64-pc-linux-gnu \
				-DLLVM_INSTALL_UTILS=ON \
				-DLLVM_THIRD_PARTY_DIR="$PWD/third-party" \
				-DLLVM_USE_PERF=ON \
				-DPACKAGE_BUGREPORT=https://gitlab.com/zillowe/zillwen/zusty/zoidberg/-/issues \
				-DCLANG_DEFAULT_PIE_ON_LINUX=ON \
				-DCLANG_LINK_CLANG_DYLIB=ON \
				-DLLD_BUILD_SHARED=ON \
				-DENABLE_LINKER_BUILD_ID=ON \
				-DCOMPILER_RT_INSTALL_PATH="/usr/lib/clang/${VER%%.*}"
			# As Arch Linux: configure again with the components the
			# packages install as LLVM_DISTRIBUTION_COMPONENTS. Only then do
			# the CMake exports (LLVMExports.cmake and Clang's) list just
			# those; otherwise they also name static libraries that are never
			# installed (LLVM 23's libLLVMSupportLSP.a), and find_package(LLVM)
			# fails for everything that uses it, such as rust's compiler-rt
			# build.
			distribution="$({ llvm_components; clang_components; lld_components; } | sort -u | paste -sd';')"
			cmake -S llvm -B build -DLLVM_DISTRIBUTION_COMPONENTS="$distribution"
			ninja -C build
			cd llvm/utils/lit
			python -m build --wheel --no-isolation
		]],
			{ SRC = src, VER = version }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	if sub == "" then
		sub = "main"
	end
	sh.run(
		components .. [[
		cd "$SRC"
		site_packages="$(python -c 'import site; print(site.getsitepackages()[0])')"
		res="usr/lib/clang/$MAJOR"
		case "$SUB" in
			main)
				install_parts llvm_components "$ROOT"
				rm -rf "$ROOT/usr/lib/clang"
				rm -f "$ROOT"/usr/lib/libLLVM*.so* "$ROOT"/usr/lib/libLTO*.so* \
					"$ROOT"/usr/lib/libRemarks*.so* "$ROOT/usr/lib/LLVMgold.so"
				;;
			libs)
				tmp="$PWD/stage-libs"
				rm -rf "$tmp"
				install_parts llvm_components "$tmp"
				install -d "$ROOT/usr/lib/bfd-plugins"
				cp -P "$tmp"/usr/lib/libLLVM*.so* "$tmp"/usr/lib/libLTO*.so* \
					"$tmp"/usr/lib/libRemarks*.so* "$tmp/usr/lib/LLVMgold.so" "$ROOT/usr/lib/"
				ln -s ../LLVMgold.so "$ROOT/usr/lib/bfd-plugins/LLVMgold.so"
				;;
			lit)
				python -m installer --destdir="$ROOT" llvm/utils/lit/dist/*.whl
				;;
			clang | clang-libs)
				tmp="$PWD/stage-clang"
				if [ ! -f "$tmp.done" ]; then
					rm -rf "$tmp"
					install_parts clang_components "$tmp"
					rm -rf "$tmp/$res/lib" "$tmp/$res/share"
					rm -f "$tmp"/usr/lib/libLTO.so* "$tmp"/usr/lib/libRemarks.so*
					rm -f "$tmp/usr/bin/llvm-offload-binary"
					install -d "$tmp$site_packages"
					mv "$tmp"/usr/lib/libear "$tmp"/usr/lib/libscanbuild "$tmp$site_packages/"
					cp -a clang/bindings/python/clang "$tmp$site_packages/"
					mv "$tmp"/usr/libexec/* "$tmp/usr/lib/clang/"
					rmdir "$tmp/usr/libexec"
					sed -i 's|libexec|lib/clang|' "$tmp/usr/bin/scan-build" \
						"$tmp$site_packages/libscanbuild/analyze.py"
					install -d "$tmp/usr/share/bash-completion/completions"
					mv "$tmp/usr/share/clang/bash-autocomplete.sh" \
						"$tmp/usr/share/bash-completion/completions/clang"
					# clang-libs: libclang, the resource headers and the Python
					# bindings.
					rm -rf "$tmp-libs"
					install -d "$tmp-libs/usr/lib/clang/$MAJOR" "$tmp-libs$site_packages"
					mv "$tmp"/usr/lib/libclang.so* "$tmp"/usr/lib/libclang-cpp.so* "$tmp-libs/usr/lib/"
					mv "$tmp/$res/include" "$tmp-libs/$res/"
					mv "$tmp$site_packages/clang" "$tmp-libs$site_packages/"
					touch "$tmp.done"
				fi
				if [ "$SUB" = clang ]; then
					cp -a "$tmp"/. "$ROOT/"
				else
					cp -a "$tmp-libs"/. "$ROOT/"
				fi
				python -m compileall -q "$ROOT$site_packages"
				;;
			compiler-rt)
				DESTDIR="$ROOT" ninja -C build install-compiler-rt
				DESTDIR="$ROOT" ninja -C build install-builtins
				install -d "$ROOT/$res/include"
				cp -a compiler-rt/include/sanitizer compiler-rt/include/xray \
					compiler-rt/include/fuzzer compiler-rt/include/profile "$ROOT/$res/include/"
				cp -a compiler-rt/include/orc_rt "$ROOT/$res/include/orc"
				install -D -m755 compiler-rt/lib/hwasan/scripts/hwasan_symbolize "$ROOT/$res/bin/hwasan_symbolize"
				install -d "$ROOT/$res/share"
				cat compiler-rt/lib/dfsan/done_abilist.txt compiler-rt/lib/dfsan/libc_ubuntu1404_abilist.txt \
					> "$ROOT/$res/share/dfsan_abilist.txt"
				find build -path '*lib/*-pc-linux-gnu/*' \( -name '*.a.syms' -o -name '*.so.syms' \) |
					while read -r syms; do
						triple="$(basename "$(dirname "$syms")")"
						install -D -m644 "$syms" "$ROOT/$res/lib/$triple/$(basename "$syms")"
					done
				# As Arch Linux: the old per-OS resource directory layout,
				# as symlinks, for tools that still look there.
				rd="$ROOT/$res/lib"
				install -d "$rd/linux"
				if [ -d "$rd/x86_64-pc-linux-gnu" ]; then
					for entry in "$rd/x86_64-pc-linux-gnu"/*; do
						[ -f "$entry" ] || continue
						b="$(basename "$entry")"
						case "$b" in
							*.syms) inner="${b%.syms}"; ext="${inner##*.}.syms"; stem="${inner%.*}" ;;
							*) ext="${b##*.}"; stem="${b%.*}" ;;
						esac
						ln -s "../x86_64-pc-linux-gnu/$b" "$rd/linux/${stem}-x86_64.${ext}"
					done
				fi
				;;
			lld)
				install_parts lld_components "$ROOT"
				install -D -m644 -t "$ROOT/usr/share/man/man1" lld/docs/ld.lld.1
				;;
		esac
	]],
		{ SRC = src, VER = version, SUB = sub, MAJOR = major }
	)
	local license = {
		main = "llvm",
		libs = "llvm",
		lit = "llvm",
		clang = "clang",
		["clang-libs"] = "clang",
		["compiler-rt"] = "compiler-rt",
		lld = "lld",
	}
	zlicense(src .. "/" .. license[sub] .. "/LICENSE.TXT")
end

-- The parts of upstream's lit suites test() runs: Arch Linux runs check-llvm,
-- check-clang, check-clang-tools and check-lld in full, which together with
-- the build does not fit a three-hour CI job. These cover each project's
-- core: LLVM's x86 code generation, its main optimiser pass (InstCombine)
-- and the object tools; clang's driver, code generation and preprocessor;
-- lld's ELF linker.
local lit_suites = {
	{ "test", "CodeGen/X86/|Transforms/InstCombine/|tools/llvm-objdump/|tools/llvm-readobj/" },
	{ "tools/clang/test", "Driver/|CodeGen/|Preprocessor/" },
	{ "tools/lld/test", "ELF/" },
}

-- Tests expected to fail on the build machine (lit's LIT_XFAIL, test paths
-- relative to their suite), each with its reason. Empty until CI shows any.
local known_lit_failures = {}

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "" then
		sub = "main"
	end
	-- The staged programs run with the build tree's libLLVM, libclang-cpp
	-- and liblld (each in another sub-package) and, for clang, with a
	-- resource directory made of the build's headers and the staged
	-- compiler-rt where that is what is tested.
	local env = { SRC = src, VER = version, MAJOR = major }
	if sub == "main" then
		-- Upstream's lit suites (the parts above); then the staged LLVM
		-- tools compile IR to an object and run it through the JIT.
		local runs = {}
		for _, s in ipairs(lit_suites) do
			table.insert(runs, string.format([["$B/bin/llvm-lit" -sv --filter '%s' "$B/%s"]], s[2], s[1]))
		end
		env.XFAIL = table.concat(known_lit_failures, ";")
		sh.run(
			[[
			B="$PWD/$SRC/build"
			ninja -C "$B" llvm-test-depends clang-test-depends lld-test-depends
			export LIT_XFAIL="$XFAIL"
			]] .. table.concat(runs, "\n") .. [[

			export LD_LIBRARY_PATH="$B/lib"
			R="$ROOT/usr/bin"
			"$R/llvm-config" --version | grep -qxF "$VER"
			w="$(mktemp -d "$PWD/llvm-test.XXXXXX")"
			cd "$w"
			cat > t.ll <<'LL'
define i32 @main() {
  %a = add i32 40, 2
  ret i32 %a
}
LL
			"$R/opt" -O2 t.ll -S -o opt.ll
			grep -q 'ret i32 42' opt.ll
			"$R/llc" -filetype=obj opt.ll -o t.o
			"$R/llvm-readelf" -h t.o | grep -q 'X86-64'
			set +e
			"$R/lli" opt.ll
			rc=$?
			set -e
			test "$rc" = 42
			cd - >/dev/null
			rm -rf "$w"
		]],
			env
		)
	elseif sub == "clang" then
		-- The staged clang compiles C and C++ (with libstdc++) to running
		-- programs, links with lld, and builds a BPF object as systemd
		-- does.
		sh.run(
			[[
			B="$PWD/$SRC/build"
			export LD_LIBRARY_PATH="$B/lib"
			cc() { "$ROOT/usr/bin/clang" -resource-dir "$B/lib/clang/$MAJOR" "$@"; }
			cxx() { "$ROOT/usr/bin/clang++" -resource-dir "$B/lib/clang/$MAJOR" "$@"; }
			cc --version | grep -qF "clang version $VER"
			# cc and c++ are alternatives, links that Zoi makes.
			test ! -e "$ROOT/usr/bin/cc"
			test ! -e "$ROOT/usr/bin/c++"
			w="$(mktemp -d "$PWD/clang-test.XXXXXX")"
			cd "$w"
			printf '#include <stdio.h>\nint main(void) { printf("%%d\\n", 6 * 7); return 0; }\n' > c.c
			cc -O2 c.c -o c
			test "$(./c)" = 42
			readelf -h c | grep -q 'DYN'
			cat > cxx.cpp <<'CPP'
#include <algorithm>
#include <iostream>
#include <vector>
int main()
{
	std::vector<int> v{3, 1, 2};
	std::sort(v.begin(), v.end());
	for (int x : v)
		std::cout << x;
	std::cout << '\n';
}
CPP
			cxx -std=c++20 -O2 cxx.cpp -o cxx
			test "$(./cxx)" = 123
			# As where the GCC compiler is not installed: with only the linker on
			# PATH. The start files, libgcc and libstdc++ are those of @core/gcc:dev.
			mkdir only-ld
			ln -s "$(command -v ld)" only-ld/ld
			(
				export PATH="$PWD/only-ld"
				cc c.c -o c-alone
				cxx -std=c++23 cxx.cpp -o cxx-alone
			)
			test "$(./c-alone)" = 42
			test "$(./cxx-alone)" = 123
			cc -fuse-ld="$B/bin/ld.lld" c.c -o c-lld
			readelf -p .comment c-lld | grep -q 'Linker: LLD'
			cat > prog.bpf.c <<'C'
#define SEC(n) __attribute__((section(n), used))
SEC("socket")
int drop_all(void *ctx) { return 0; }
char LICENSE[] SEC("license") = "GPL";
C
			cc -target bpf -O2 -g -c prog.bpf.c -o prog.bpf.o
			"$B/bin/llvm-readelf" -h prog.bpf.o | grep -qE 'EM_BPF|Linux BPF'
			"$B/bin/llvm-readelf" -S prog.bpf.o | grep -q ' socket '
			"$B/bin/llvm-readelf" -S prog.bpf.o | grep -q '\.BTF '
			cd - >/dev/null
			rm -rf "$w"
		]],
			env
		)
	elseif sub == "lld" then
		-- The staged ld.lld links an object the build's clang compiled.
		sh.run(
			[[
			B="$PWD/$SRC/build"
			export LD_LIBRARY_PATH="$B/lib"
			"$ROOT/usr/bin/ld.lld" --version | grep -qF "LLD $VER"
			w="$(mktemp -d "$PWD/lld-test.XXXXXX")"
			printf 'int main(void) { return 7; }\n' > "$w/m.c"
			"$B/bin/clang" -fuse-ld="$ROOT/usr/bin/ld.lld" "$w/m.c" -o "$w/m"
			set +e
			"$w/m"
			rc=$?
			set -e
			test "$rc" = 7
			rm -rf "$w"
		]],
			env
		)
	elseif sub == "compiler-rt" then
		-- AddressSanitizer from the staged compiler-rt catches an overflow.
		sh.run(
			[[
			B="$PWD/$SRC/build"
			export LD_LIBRARY_PATH="$B/lib"
			w="$(mktemp -d "$PWD/crt-test.XXXXXX")"
			mkdir -p "$w/rd"
			cp -a "$B/lib/clang/$MAJOR/include" "$w/rd/"
			ln -s "$ROOT/usr/lib/clang/$MAJOR/lib" "$w/rd/lib"
			printf 'int main(void) { int a[4]; volatile int i = 4; return a[i]; }\n' > "$w/asan.c"
			"$B/bin/clang" -resource-dir "$w/rd" -fsanitize=address -g "$w/asan.c" -o "$w/asan"
			if ASAN_OPTIONS=detect_leaks=0 "$w/asan" 2> "$w/asan.log"; then
				echo "ASan missed an overflow" >&2
				exit 1
			fi
			grep -q 'stack-buffer-overflow' "$w/asan.log"
			rm -rf "$w"
		]],
			env
		)
	elseif sub == "clang-libs" then
		-- The libclang Python bindings parse a function through the staged
		-- libclang; the resource headers are there.
		sh.run(
			[[
			B="$PWD/$SRC/build"
			test -f "$ROOT/usr/lib/clang/$MAJOR/include/stddef.h"
			sp="$(ls -d "$ROOT"/usr/lib/python3*/site-packages)"
			LD_LIBRARY_PATH="$ROOT/usr/lib:$B/lib" PYTHONPATH="$sp" LIBCLANG="$(ls "$ROOT"/usr/lib/libclang.so.* | head -1)" python3 -c '
import os
from clang import cindex
cindex.Config.set_library_file(os.environ["LIBCLANG"])
tu = cindex.Index.create().parse("t.c", unsaved_files=[("t.c", "int zoi(void) { return 1; }")])
assert [c.spelling for c in tu.cursor.get_children()] == ["zoi"]
'
		]],
			env
		)
	elseif sub == "libs" then
		sh.run(
			[[
			ls "$ROOT"/usr/lib/libLLVM.so.* >/dev/null
			test -L "$ROOT/usr/lib/bfd-plugins/LLVMgold.so"
			nm -D --defined-only "$ROOT"/usr/lib/libLLVM.so.* | grep -q LLVMContextCreate
		]],
			env
		)
	elseif sub == "lit" then
		sh.run([[
			sp="$(ls -d "$ROOT"/usr/lib/python3*/site-packages)"
			PYTHONPATH="$sp" python3 "$ROOT/usr/bin/lit" --version
		]])
	end
	return true
end
