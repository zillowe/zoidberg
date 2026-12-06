local version = ZOI.VERSION or "22.1.8"
-- The hash matches Gentoo's Manifest and Alpine Linux's APKBUILD. The
-- release is also signed; the signature is verified below.
local sha512 = "2615b20ba08534f83ab8ecc7b5ba43b5f1dfcf9cdb2534a32fcdbf0ccdd9a008b46276e45ef26ed9377f65b5e4ae89ea798f3863fd034484b5715140f3a7b35c"
-- LLVM's release managers, who take turns signing releases; listed as
-- valid keys by Arch Linux.
local signing_keys = {
	"474E22316ABF4785A88C6E8EA2C794A986419D8A", -- Tom Stellard
	"D574BD5D1D0E98895E3BF90044F2485E45D59042", -- Tobias Hieta
	"FFB3368980F3E6BB5737145A316C56D064CACBA5", -- Douglas Yung
	"71046D1E9C6656BDD61171873E83BABF4A4F9E85", -- Cullen Rhodes
}

metadata({
	name = "llvm22",
	repo = "core",
	version = version,
	revision = "1",
	description = "Compiler infrastructure (LLVM 22)",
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
	-- Installed under /usr/lib/llvm22, with <tool>-22 links in /usr/bin.
	sub_bins = { libs = {}, clang = {}, lld = {} },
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
			commands = { "llc-22" },
			hints = { dnf = "llvm22", pacman = "llvm22" },
		},
		libs = {
			libs = { "libLLVM.so.22.1" },
			hints = { dnf = "llvm22-libs" },
		},
		clang = {
			libs = { "libclang-cpp.so.22.1", "libclang.so.22.1" },
			hints = { dnf = "clang22-libs" },
		},
		lld = {
			libs = {
				"liblldCOFF.so.22.1",
				"liblldCommon.so.22.1",
				"liblldELF.so.22.1",
				"liblldMachO.so.22.1",
				"liblldMinGW.so.22.1",
				"liblldWasm.so.22.1",
			},
			hints = { dnf = "lld22-libs" },
		},
	},
	-- LLVM 22 for software that needs it (Zig), as Arch Linux's llvm22,
	-- llvm22-libs, clang22 and lld22, built here from one tree. Not built:
	-- Arch's compiler-rt22, clang22's extra tools and its documentation.
	sub_packages = { "main", "libs", "clang", "lld" },
	main_subs = { "main" },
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
					"zoi:@core/libffi",
					"zoi:@core/libxml2",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/python",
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
					"zoi:@core/llvm22:libs",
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
			clang = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/llvm22:libs",
				},
			},
			lld = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/llvm22:libs",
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
	-- Arch Linux's llvm22 fix and clang22 patches; the bundled
	-- Findzstd.cmake removed, and lld's shared libraries (Arch's lld22 is
	-- built with BUILD_SHARED_LIBS), which Zig links.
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

function build()
	if UTILS.FS.exists(BUILD_DIR .. "/.zoi-built") then
		return
	end
	-- Arch Linux's options for llvm22, clang22 and lld22, in one build.
	cmd(
		[[
		cd "llvm-project-$VER.src"
		CFLAGS="${CFLAGS/-g /-g1 }"
		CXXFLAGS="${CXXFLAGS/-g /-g1 }"
		cmake -S llvm -B build -G Ninja \
			-DCMAKE_BUILD_TYPE=Release \
			-DCMAKE_INSTALL_PREFIX=/usr/lib/llvm22 \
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
			-DLLVM_ENABLE_PROJECTS='clang;lld' \
			-DLLVM_HOST_TRIPLE=x86_64-pc-linux-gnu \
			-DLLVM_INSTALL_UTILS=ON \
			-DLLVM_USE_PERF=ON \
			-DCLANG_DEFAULT_PIE_ON_LINUX=ON \
			-DCLANG_LINK_CLANG_DYLIB=ON \
			-DLLD_BUILD_SHARED=ON \
			-DENABLE_LINKER_BUILD_ID=ON
		ninja -C build
		rm -rf "$BUILD_DIR/stage"
		DESTDIR="$BUILD_DIR/stage" ninja -C build install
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
	-- One install, split by path. The static component libraries are not
	-- shipped, as Arch Linux's distribution components leave them out.
	cmd(
		[[
		s="$BUILD_DIR/stage"
		p=usr/lib/llvm22
		major="${VER%%.*}"
		minor="${VER%.*}"
		take() {
			for f in "$@"; do
				[ -e "$s/$f" ] || [ -L "$s/$f" ] || continue
				mkdir -p "$ROOT/$(dirname "$f")"
				cp -a "$s/$f" "$ROOT/$f"
			done
		}
		case "$SUB" in
			libs)
				# As Arch Linux: libLLVM in /usr/lib, linked from the prefix.
				mkdir -p "$ROOT/usr/lib" "$ROOT/$p/lib"
				for l in "libLLVM-$major.so" "libLLVM.so.$minor"; do
					cp -a "$s/$p/lib/$l" "$ROOT/usr/lib/"
					ln -s "../../$l" "$ROOT/$p/lib/$l"
				done
				cp -a "$s/$p/lib/LLVMgold.so" "$ROOT/$p/lib/"
				;;
			clang)
				cd "$s"
				take $p/bin/clang* $p/bin/c-index-test $p/bin/diagtool $p/bin/scan-* \
					$p/bin/git-clang-format $p/bin/hmaptool $p/bin/analyze-build $p/bin/intercept-build
				take $p/include/clang $p/include/clang-c $p/lib/cmake/clang $p/lib/clang \
					$p/lib/libear $p/lib/libscanbuild $p/libexec $p/share/clang $p/share/scan-build $p/share/scan-view \
					$p/share/man/man1/scan-build.1
				for f in $p/lib/libclang*.so*; do take "$f"; done
				cd "$ROOT"
				# As Arch Linux: libclang-cpp and libclang in /usr/lib too.
				mkdir -p usr/lib
				mv "$p/lib/libclang-cpp.so.$minor" usr/lib/
				ln -s "../../libclang-cpp.so.$minor" "$p/lib/libclang-cpp.so.$minor"
				ln -s "llvm22/lib/libclang.so.$minor" "usr/lib/libclang.so.$minor"
				;;
			lld)
				cd "$s"
				take $p/bin/lld $p/bin/ld.lld $p/bin/ld64.lld $p/bin/lld-link $p/bin/wasm-ld \
					$p/include/lld $p/lib/cmake/lld
				for f in $p/lib/liblld*.so*; do take "$f"; done
				cd "$ROOT"
				mkdir -p usr/lib
				for l in COFF Common ELF MachO MinGW Wasm; do
					lib="liblld$l.so.$minor"
					[ -e "$p/lib/$lib" ] || continue
					mv "$p/lib/$lib" usr/lib/
					ln -s "../../$lib" "$p/lib/$lib"
				done
				;;
			main)
				cp -a "$s"/. "$ROOT/"
				cd "$ROOT"
				# Everything not in the other sub-packages.
				rm -f $p/lib/libLLVM-*.so $p/lib/libLLVM.so.* $p/lib/LLVMgold.so
				rm -rf $p/bin/clang* $p/bin/c-index-test $p/bin/diagtool $p/bin/scan-* \
					$p/bin/git-clang-format $p/bin/hmaptool $p/bin/analyze-build $p/bin/intercept-build \
					$p/include/clang $p/include/clang-c $p/lib/cmake/clang $p/lib/clang \
					$p/lib/libear $p/lib/libscanbuild $p/libexec $p/share/clang $p/share/scan-build \
					$p/share/scan-view $p/share/man/man1/scan-build.1 $p/lib/libclang*.so*
				rm -rf $p/bin/lld $p/bin/ld.lld $p/bin/ld64.lld $p/bin/lld-link $p/bin/wasm-ld \
					$p/include/lld $p/lib/cmake/lld $p/lib/liblld*
				find $p/lib -maxdepth 1 -name '*.a' -delete
				# As Arch Linux: <tool>-22 in /usr/bin.
				mkdir -p usr/bin
				for b in $p/bin/*; do
					ln -s "../lib/llvm22/bin/${b##*/}" "usr/bin/${b##*/}-$major"
				done
				;;
		esac
	]],
		{ check = true, env = { VER = version, SUB = sub } }
	)
	local src = "llvm-project-" .. version .. ".src"
	local license = { main = "llvm", libs = "llvm", clang = "clang", lld = "lld" }
	zlicense(src .. "/" .. license[sub] .. "/LICENSE.TXT")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[test -x "$ROOT/usr/lib/llvm22/bin/llvm-config" && test -L "$ROOT/usr/bin/llvm-config-22"]],
		libs = [[ls "$ROOT"/usr/lib/libLLVM.so.*]],
		clang = [[test -x "$ROOT/usr/lib/llvm22/bin/clang" && ls "$ROOT"/usr/lib/libclang-cpp.so.*]],
		lld = [[test -x "$ROOT/usr/lib/llvm22/bin/lld" && ls "$ROOT"/usr/lib/liblldELF.so.*]],
	}
	cmd(checks[sub ~= "" and sub or "main"], { check = true })
	return true
end
