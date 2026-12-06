local version = ZOI.VERSION or "23.1.7"
-- The hash is from Gentoo's Manifest (Alpine has not packaged this release yet). The
-- release is also signed; the signature is verified below.
local sha512 = "5a77bcf1e976c572b9642fe9bbdf723dcef914bdc567947e9ee8e8f2d589bc3e207554e32ee5a5a5b11f20e1dd506428126c2fd6b0832457aea4b7d1ba61687a"
-- LLVM's release managers, who take turns signing releases; listed as
-- valid keys by Arch Linux.
local signing_keys = {
	"474E22316ABF4785A88C6E8EA2C794A986419D8A", -- Tom Stellard
	"D574BD5D1D0E98895E3BF90044F2485E45D59042", -- Tobias Hieta
	"FFB3368980F3E6BB5737145A316C56D064CACBA5", -- Douglas Yung
	"71046D1E9C6656BDD61171873E83BABF4A4F9E85", -- Cullen Rhodes
}

metadata({
	name = "llvm",
	repo = "core",
	version = version,
	revision = "1",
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
	-- are not built.
	sub_packages = { "main", "libs", "lit", "clang", "clang-libs", "compiler-rt", "lld" },
	main_subs = { "main" },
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
					"zoi:@core/gcc",
					"zoi:@core/gcc:libgcc",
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	-- prepare() runs again for every sub-package in the same build
	-- directory; download, verify and unpack only once.
	if UTILS.FS.exists(BUILD_DIR .. "/.zoi-prepared") then
		return
	end
	local tarball = "llvm-project-" .. version .. ".src.tar.xz"
	cmd(
		[[
		base="https://github.com/llvm/llvm-project/releases/download/llvmorg-$VER"
		curl -sSfL --retry 3 --retry-all-errors "$base/llvm-project-$VER.src.tar.xz" -o "llvm-project-$VER.src.tar.xz"
		curl -sSfL --retry 3 --retry-all-errors "$base/llvm-project-$VER.src.tar.xz.sig" -o "llvm-project-$VER.src.tar.xz.sig"
		echo "$SHA512  llvm-project-$VER.src.tar.xz" | sha512sum -c -
	]],
		opts
	)
	local verified = false
	for _, fpr in ipairs(signing_keys) do
		local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. fpr .. ".asc"
		if verifySignature(tarball, tarball .. ".sig", key) then
			verified = true
			break
		end
	end
	if not verified then
		error("bad upstream signature on " .. tarball)
	end
	-- As Arch Linux: clang's stack protector on by default and its ArmPL
	-- driver revert; the bundled Findzstd.cmake removed so the system zstd
	-- is found; and lld's shared libraries.
	cmd(
		[[
		tar -xf "llvm-project-$VER.src.tar.xz"
		cd "llvm-project-$VER.src"
		for p in "$PKGLUADIR"/patches/*.patch; do
			patch -Np1 -i "$p"
		done
		rm llvm/cmake/modules/Findzstd.cmake
		sed -i 's/^  if(ARG_SHARED)$/  if(ARG_SHARED OR LLD_BUILD_SHARED)/' lld/cmake/modules/AddLLD.cmake
		touch "$BUILD_DIR/.zoi-prepared"
	]],
		opts
	)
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
	-- build() runs again for every sub-package; the first run builds all.
	if UTILS.FS.exists(BUILD_DIR .. "/.zoi-built") then
		return
	end
	-- Arch Linux's options for the projects built here, without its tests
	-- (not run here) and the GoogleTest copy installed for them.
	cmd(
		components .. [[
		cd "llvm-project-$VER.src"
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
			-DLLVM_INCLUDE_TESTS=OFF \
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
		# As Arch Linux: configure again with the components the packages
		# install as LLVM_DISTRIBUTION_COMPONENTS. Only then do the CMake
		# exports (LLVMExports.cmake and Clang's) list just those; otherwise
		# they also name static libraries that are never installed (LLVM 23's
		# libLLVMSupportLSP.a), and find_package(LLVM) fails for everything
		# that uses it, such as rust's compiler-rt build.
		distribution="$({ llvm_components; clang_components; lld_components; } | sort -u | paste -sd';')"
		cmake -S llvm -B build -DLLVM_DISTRIBUTION_COMPONENTS="$distribution"
		ninja -C build
		cd llvm/utils/lit
		python -m build --wheel --no-isolation
		touch "$BUILD_DIR/.zoi-built"
	]],
		opts
	)
end


function package(args)
	local sub = (args and args.sub) or "main"
	if sub == "" then
		sub = "main"
	end
	local major = version:match("^(%d+)")
	cmd(
		components .. [[
		cd "llvm-project-$VER.src"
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
		{ check = true, env = { VER = version, SUB = sub, MAJOR = major } }
	)
	local src = "llvm-project-" .. version .. ".src"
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

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- libLLVM is in the libs sub-package; the build tree has it.
		main = [[LD_LIBRARY_PATH="$BUILD/llvm-project-$VER.src/build/lib" "$ROOT/usr/bin/llvm-config" --version | grep -Fx "$VER"]],
		libs = [[ls "$ROOT"/usr/lib/libLLVM.so*]],
		lit = [[ls "$ROOT"/usr/bin/lit]],
		clang = [[test -x "$ROOT/usr/bin/clang"]],
		["clang-libs"] = [[ls "$ROOT"/usr/lib/libclang.so* && test -f "$ROOT/usr/lib/clang/${VER%%.*}/include/stddef.h"]],
		["compiler-rt"] = [[ls "$ROOT/usr/lib/clang/${VER%%.*}/lib/x86_64-pc-linux-gnu/"libclang_rt.builtins*]],
		lld = [[test -x "$ROOT/usr/bin/lld"]],
	}
	cmd(checks[sub ~= "" and sub or "main"], { check = true, env = { VER = version, BUILD = BUILD_DIR } })
	return true
end
