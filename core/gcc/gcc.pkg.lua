local version = ZOI.VERSION or "16.2.0"
local sha512 = "c51c30ca7422d0cbecf504b2e0f33c3aca31e0f90a76b65217f465163fa6fa17b3f5de39e145c47e5bab90ac0ce7fff3b03c8d553ae36e01faaea5a50f8648d1"
-- Upstream signs releases (key 13975A70E63C361C73AE69EF6EEB81F8981C74C7, Richard
-- Biener, signing subkey 7F74F97C103468EE5D750B583AB00996FC26A641, listed in the
-- GNU keyring), but the key is only bound with SHA-1 self-signatures, which
-- Zoi's verifier rejects. The pinned hash matches Gentoo's Manifest for this
-- file (Gentoo verifies the signature); the pinned hash is the trust anchor.

metadata({
	name = "gcc",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "The GNU Compiler Collection - C and C++ frontends and runtimes",
	website = "https://gcc.gnu.org",
	license = "GPL-3.0-or-later WITH GCC-exception-3.1 AND GFDL-1.3-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.fsf.org",
	},
	bins = {
		"c++",
		"c89",
		"c99",
		"cc",
		"g++",
		"gcc",
		"gcc-ar",
		"gcc-nm",
		"gcc-ranlib",
		"gcov",
		"gcov-dump",
		"gcov-tool",
	},
	-- Binaries of sub-packages other than the ones above.
	sub_bins = {
		["gcc-libs"] = {},
		libgcc = {},
		["libstdc++"] = {},
		libatomic = {},
		libgomp = {},
		libquadmath = {},
		libitm = {},
		libasan = {},
		libubsan = {},
		libtsan = {},
		liblsan = {},
		libhwasan = {},
		["gcc-fortran"] = { "f95", "gfortran", "x86_64-pc-linux-gnu-gfortran" },
		libgfortran = {},
		["gcc-go"] = {
			"gccgo",
			"go",
			"gofmt",
			"x86_64-pc-linux-gnu-gccgo",
		},
		libgo = {},
		["gcc-objc"] = {},
		libobjc = {},
		["gcc-rust"] = { "gccrs", "x86_64-pc-linux-gnu-gccrs" },
		["gcc-m2"] = { "gm2", "x86_64-pc-linux-gnu-gm2" },
		libgm2 = {},
		["gcc-gcobol"] = {
			"gcobc",
			"gcobol",
			"x86_64-pc-linux-gnu-gcobc",
			"x86_64-pc-linux-gnu-gcobol",
		},
		libgcobol = {},
		libgccjit = {},
		["lto-dump"] = { "lto-dump" },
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
	-- On other systems the host's own GCC packages stand in for these
	-- (the libraries each sub-package installs, or its compiler command).
	sub_compat = {
		main = {
			commands = { "gcc" },
			hints = { dnf = "gcc", pacman = "gcc" },
		},
		libgcc = {
			libs = { "libgcc_s.so.1" },
			hints = { dnf = "libgcc", apt = "libgcc-s1", pacman = "gcc-libs", zypper = "libgcc_s1" },
		},
		["libstdc++"] = {
			libs = { "libstdc++.so.6" },
			hints = { dnf = "libstdc++" },
		},
		libatomic = {
			libs = { "libatomic.so.1" },
			hints = { dnf = "libatomic" },
		},
		libgomp = {
			libs = { "libgomp.so.1" },
			hints = { dnf = "libgomp" },
		},
		libquadmath = {
			libs = { "libquadmath.so.0" },
			hints = { dnf = "libquadmath" },
		},
		libitm = {
			libs = { "libitm.so.1" },
			hints = { dnf = "libitm" },
		},
		libasan = {
			libs = { "libasan.so.8" },
			hints = { dnf = "libasan" },
		},
		libubsan = {
			libs = { "libubsan.so.1" },
			hints = { dnf = "libubsan" },
		},
		libtsan = {
			libs = { "libtsan.so.2" },
			hints = { dnf = "libtsan" },
		},
		liblsan = {
			libs = { "liblsan.so.0" },
			hints = { dnf = "liblsan" },
		},
		libhwasan = {
			libs = { "libhwasan.so.0" },
			hints = { dnf = "libhwasan" },
		},
		libgfortran = {
			libs = { "libgfortran.so.5" },
			hints = { dnf = "libgfortran" },
		},
		libgo = {
			libs = { "libgo.so.25" },
			hints = { dnf = "libgo" },
		},
		libobjc = {
			libs = { "libobjc.so.4" },
			hints = { dnf = "libobjc" },
		},
		libgcobol = {
			libs = { "libgcobol.so.2" },
			hints = { dnf = "libgcobol" },
		},
		libgccjit = {
			libs = { "libgccjit.so.0" },
			hints = { dnf = "libgccjit" },
		},
		["gcc-fortran"] = {
			commands = { "gfortran" },
			hints = { dnf = "gcc-gfortran", pacman = "gcc-fortran" },
		},
		["gcc-go"] = {
			commands = { "gccgo" },
			hints = { dnf = "gcc-go", pacman = "gcc-go" },
		},
		["gcc-rust"] = {
			commands = { "gccrs" },
		},
		["gcc-m2"] = {
			commands = { "gm2" },
			hints = { dnf = "gcc-gm2", pacman = "gcc-m2" },
		},
		["gcc-gcobol"] = {
			commands = { "gcobol" },
			hints = { dnf = "gcc-gcobol" },
		},
		["lto-dump"] = {
			commands = { "lto-dump" },
			hints = { dnf = "gcc" },
		},
	},
	zsa = false,
	sub_packages = {
		"main",
		"gcc-libs",
		"libgcc",
		"libstdc++",
		"libatomic",
		"libgomp",
		"libquadmath",
		"libitm",
		"libasan",
		"libubsan",
		"libtsan",
		"liblsan",
		"libhwasan",
		"gcc-fortran",
		"libgfortran",
		"gcc-go",
		"libgo",
		"gcc-objc",
		"libobjc",
		"gcc-rust",
		"gcc-m2",
		"libgm2",
		"gcc-gcobol",
		"libgcobol",
		"libgccjit",
		"lto-dump",
	},
	main_subs = { "main" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/binutils",
					"zoi:@core/bison",
					"zoi:@core/diffutils",
					"zoi:@core/doxygen",
					"zoi:@core/flex",
					"zoi:@core/gawk",
					"zoi:@core/curl",
					"zoi:@core/gmp",
					"zoi:@core/libisl",
					"zoi:@core/libmpc",
					"zoi:@core/make",
					"zoi:@core/mpfr",
					"zoi:@core/patch",
					"zoi:@core/python",
					"zoi:@core/rust",
					"zoi:@core/sed",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		sub_packages = {
			main = {
				required = {
					"zoi:@core/binutils",
					"zoi:@core/gmp",
					"zoi:@core/libisl",
					"zoi:@core/libmpc",
					"zoi:@core/mpfr",
					"zoi:@core/zstd",
					"zoi:@core/glibc",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/gcc:libatomic",
					"zoi:@core/gcc:libgomp",
					"zoi:@core/gcc:libasan",
					"zoi:@core/gcc:libubsan",
					"zoi:@core/gcc:libtsan",
					"zoi:@core/gcc:liblsan",
					"zoi:@core/gcc:libhwasan",
				},
			},
			libgcc = {
				required = {
					"zoi:@core/glibc",
				},
			},
			["libstdc++"] = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/gcc:libgcc",
				},
			},
			["gcc-libs"] = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/gcc:libatomic",
					"zoi:@core/gcc:libgomp",
					"zoi:@core/gcc:libquadmath",
					"zoi:@core/gcc:libitm",
					"zoi:@core/gcc:libasan",
					"zoi:@core/gcc:libubsan",
					"zoi:@core/gcc:libtsan",
					"zoi:@core/gcc:liblsan",
					"zoi:@core/gcc:libhwasan",
				},
			},
			libatomic = {
				required = {
					"zoi:@core/glibc",
				},
			},
			libgomp = {
				required = {
					"zoi:@core/glibc",
				},
			},
			libquadmath = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/gcc:libgcc",
				},
			},
			libitm = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/gcc:libgcc",
				},
			},
			libasan = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
				},
			},
			libubsan = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
				},
			},
			libtsan = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
				},
			},
			liblsan = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
				},
			},
			libhwasan = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
				},
			},
			["gcc-fortran"] = {
				required = {
					"zoi:@core/gcc:main",
					"zoi:@core/gcc:libgfortran",
				},
			},
			libgfortran = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/gcc:libgcc",
				},
			},
			["gcc-go"] = {
				required = {
					"zoi:@core/gcc:main",
					"zoi:@core/gcc:libgo",
				},
			},
			libgo = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/gcc:libgcc",
				},
			},
			["gcc-objc"] = {
				required = {
					"zoi:@core/gcc:main",
					"zoi:@core/gcc:libobjc",
				},
			},
			libobjc = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/gcc:libgcc",
				},
			},
			["gcc-rust"] = {
				required = {
					"zoi:@core/gcc:main",
				},
			},
			["gcc-m2"] = {
				required = {
					"zoi:@core/gcc:main",
					"zoi:@core/gcc:libgm2",
				},
			},
			libgm2 = {
				required = {
					"zoi:@core/glibc",
				},
			},
			["gcc-gcobol"] = {
				required = {
					"zoi:@core/gcc:main",
					"zoi:@core/gcc:libgcobol",
				},
			},
			libgcobol = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
				},
			},
			libgccjit = {
				required = {
					"zoi:@core/gcc:main",
				},
			},
			["lto-dump"] = {
				required = {
					"zoi:@core/gcc:main",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		# prepare() runs again for every sub-package in the same build
		# directory; download, unpack and patch only once.
		if [ -f "gcc-$VER/.zoi-prepared" ]; then
			exit 0
		fi
		fetch() {
			for base in \
				"https://ftpmirror.gnu.org/gnu/gcc/gcc-$VER" \
				"https://mirrors.kernel.org/gnu/gcc/gcc-$VER" \
				"https://ftp.gnu.org/gnu/gcc/gcc-$VER"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "gcc-$VER.tar.xz"
		echo "$SHA512  gcc-$VER.tar.xz" | sha512sum -c -
		tar -xf "gcc-$VER.tar.xz"

		cd "gcc-$VER"
		# Fixes from the releases/gcc-16 branch made after the release
		patch -Np1 -i "$PKGLUADIR/patches/0001-backports-from-releases-gcc-16.patch"

		# Arch Linux installs x86_64 libraries into /usr/lib rather than /usr/lib64
		sed -i '/m64=/s/lib64/lib/' gcc/config/i386/t-linux64

		# Tune branch prediction cost
		patch -Np1 -i "$PKGLUADIR/patches/tune_branch_prediction_cost.patch"
		touch .zoi-prepared
		cd ..

		mkdir -p gcc-build libgccjit-build split
	]],
		opts
	)
end

function build()
	-- build() runs again for every sub-package in the same build directory;
	-- the first run builds everything, the later ones have nothing to do.
	if UTILS.FS.exists(BUILD_DIR .. "/.zoi-built") then
		return
	end
	cmd(
		[[
		CHOST="${CHOST:-x86_64-pc-linux-gnu}"
		CARCH="${CARCH:-x86_64}"
		_pkgver="$VER"
		_libdir="usr/lib/gcc/$CHOST/${_pkgver%%.*}"

		_confflags=(
			--prefix=/usr
			--libdir=/usr/lib
			--libexecdir=/usr/lib
			--mandir=/usr/share/man
			--infodir=/usr/share/info
			--with-bugurl=https://gitlab.com/zillowe/zillwen/zusty/zoidberg/-/issues
			--with-gcc-major-version-only
			--with-linker-hash-style=gnu
			--with-system-zlib
			--enable-cet=auto
			--enable-checking=release
			--enable-clocale=gnu
			--enable-default-pie
			--enable-default-ssp
			--enable-gnu-indirect-function
			--enable-gnu-unique-object
			--enable-libstdcxx-backtrace
			--enable-linker-build-id
			--enable-lto
			--disable-multilib
			--enable-plugin
			--enable-shared
			--enable-threads=posix
			--disable-fixincludes
			--disable-libssp
			--disable-libstdcxx-pch
			--disable-werror
		)

		# Arch Linux's languages and options, except that Parlex builds no
		# Ada or D front ends and no 32-bit (multilib) libraries.
		if [ ! -f gcc-build/gcc/xgcc ]; then
			cd gcc-build
			CFLAGS=${CFLAGS/-Werror=format-security/}
			CXXFLAGS=${CXXFLAGS/-Werror=format-security/}

			../gcc-$VER/configure \
				--enable-languages=c,c++,fortran,go,lto,m2,objc,obj-c++,rust,cobol \
				--disable-bootstrap \
				"${_confflags[@]}"

			make -O -j"$(nproc)" LDFLAGS_FOR_TARGET="$LDFLAGS"

			# Documentation (needs doxygen; optional, so a failure is not fatal)
			make -O -C "$CHOST/libstdc++-v3/doc" doc-man-doxygen || true
			cd ..
		fi

		# Build libgccjit separately
		if [ ! -f libgccjit-build/gcc/libgccjit.so ]; then
			cd libgccjit-build
			../gcc-$VER/configure \
				--enable-languages=jit \
				--disable-bootstrap \
				--enable-host-shared \
				"${_confflags[@]}"

			make -O -j"$(nproc)" all-gcc
			cp -a gcc/libgccjit.so* ../gcc-build/gcc/
			cd ..
		fi

		# Perform complete staging and splitting
		SPLIT_ROOT="$(pwd)/split_root"
		rm -rf "$SPLIT_ROOT" split
		mkdir -p "$SPLIT_ROOT" split

		make -C gcc-build DESTDIR="$SPLIT_ROOT" install
		make -C gcc-build/gcc DESTDIR="$SPLIT_ROOT" jit.install-common jit.install-info

		# Absolute destination, fixed here: _pick runs from inside SPLIT_ROOT,
		# where $(pwd) would put the picked files back into the staging root
		# (and so into the main package) instead of split/<sub>.
		SPLIT_DIR="$(pwd)/split"

		_pick() {
			local p="$1"; shift
			for f in "$@"; do
				[ -e "$f" ] || [ -L "$f" ] || continue
				local rel="${f#$SPLIT_ROOT/}"
				local d="$SPLIT_DIR/$p/$rel"
				mkdir -p "$(dirname "$d")"
				mv "$f" "$d"
				rmdir -p --ignore-fail-on-non-empty "$(dirname "$f")" 2>/dev/null || true
			done
		}

		(
			cd "$SPLIT_ROOT"

			# Internal *.so symlinks to ensure shared linking
			for _so in libatomic.so libstdc++.so; do
				mkdir -p "$_libdir"
				if [ -f "usr/lib/$_so" ]; then
					ln -sf "../../$_so" "$_libdir/$_so"
				fi
			done

			# Sub-package splitting
			_pick gcc-fortran usr/bin/gfortran usr/bin/*-gfortran
			_pick gcc-fortran $_libdir/finclude
			_pick gcc-fortran $_libdir/libcaf_shmem.a $_libdir/libcaf_single.a
			_pick gcc-fortran $_libdir/f951 $_libdir/include/ISO_Fortran_binding.h
			_pick gcc-fortran usr/lib/libgfortran.spec
			_pick gcc-fortran usr/share/info/gfortran.info usr/share/man/man1/gfortran.1

			_pick gcc-gcobol usr/bin/gcobc usr/bin/gcobol usr/bin/*-gcobc usr/bin/*-gcobol
			_pick gcc-gcobol $_libdir/cobol $_libdir/cobol1
			_pick gcc-gcobol usr/lib/libgcobol.spec
			_pick gcc-gcobol usr/share/man/man1/gcobol.1 usr/share/man/man3/gcobol-io.3

			_pick gcc-go usr/bin/gccgo usr/bin/go usr/bin/gofmt usr/bin/*-gccgo
			_pick gcc-go $_libdir/buildid $_libdir/cgo $_libdir/go1 $_libdir/test2json $_libdir/vet
			_pick gcc-go usr/lib/go usr/lib/libgo*.a
			_pick gcc-go usr/share/info/gccgo.info usr/share/man/man1/gccgo.1 usr/share/man/man1/go.1 usr/share/man/man1/gofmt.1

			_pick gcc-m2 usr/bin/gm2 usr/bin/*-gm2 $_libdir/cc1gm2 usr/share/info/m2.info usr/share/man/man1/gm2.1

			_pick gcc-objc $_libdir/include/objc $_libdir/cc1obj*

			_pick gcc-rust usr/bin/gccrs usr/bin/*-gccrs $_libdir/crab1

			_pick libasan usr/lib/libasan.*
			_pick libatomic usr/lib/libatomic.* $_libdir/libatomic.so
			_pick libgcc usr/lib/libgcc_s.so.*
			_pick libgccjit usr/include/libgccjit* usr/lib/libgccjit.* usr/share/info/libgccjit.info
			_pick libgcobol usr/lib/libgcobol.*
			_pick libgfortran usr/lib/libgfortran.*
			_pick libgm2 $_libdir/m2 usr/lib/libm2*
			_pick libgo usr/lib/libgo.*
			_pick libgomp usr/lib/libgomp.* usr/share/info/libgomp.info
			_pick libhwasan usr/lib/libhwasan.*
			_pick libitm usr/lib/libitm.* usr/share/info/libitm.info
			_pick liblsan usr/lib/liblsan.*
			_pick libobjc usr/lib/libobjc.*
			_pick libquadmath usr/lib/libquadmath.* usr/share/info/libquadmath.info
			_pick libstdc++ usr/lib/libstdc++.* usr/share/locale/*/LC_MESSAGES/libstdc++.mo
			_pick libtsan usr/lib/libtsan.*
			_pick libubsan usr/lib/libubsan.*
			_pick lto-dump usr/bin/lto-dump usr/share/man/man1/lto-dump.1

			# Internal library files moved into _libdir
			mv usr/lib/libgcc_s*.so "$_libdir/" 2>/dev/null || true
			mv usr/lib/libatomic*.a usr/lib/libatomic_asneeded.so "$_libdir/" 2>/dev/null || true
			mv usr/lib/*_preinit.o "$_libdir/" 2>/dev/null || true
			mv usr/lib/*.spec "$_libdir/" 2>/dev/null || true
			mv usr/lib/libstdc++*.a "$_libdir/" 2>/dev/null || true
			mv usr/lib/libsupc++.a "$_libdir/" 2>/dev/null || true
		)

		# Sub-package post-processing
		# 1. gcc-fortran
		if [ -d split/gcc-fortran ]; then
			ln -sf gfortran split/gcc-fortran/usr/bin/f95
			mv split/gcc-fortran/usr/lib/libgfortran.spec "split/gcc-fortran/$_libdir/" 2>/dev/null || true
		fi

		# 2. gcc-gcobol
		if [ -d split/gcc-gcobol ]; then
			mv split/gcc-gcobol/usr/lib/libgcobol.spec "split/gcc-gcobol/$_libdir/" 2>/dev/null || true
		fi

		# Remainder in SPLIT_ROOT is the main "gcc" compiler package
		mkdir -p split/main
		cp -a "$SPLIT_ROOT"/* split/main/

		# Main GCC compiler adjustments
		mkdir -p split/main/usr/share/gdb/auto-load/usr/lib split/main/usr/lib/bfd-plugins
		if [ -d split/libstdc++ ]; then
			mv split/libstdc++/usr/lib/libstdc++.so.*-gdb.py split/main/usr/share/gdb/auto-load/usr/lib/ 2>/dev/null || true
		fi
		ln -sf "/$_libdir/liblto_plugin.so" split/main/usr/lib/bfd-plugins/liblto_plugin.so
		ln -sf gcc split/main/usr/bin/cc

		for binary in c++ g++ gcc gcc-ar gcc-nm gcc-ranlib; do
			ln -sf "/usr/bin/$binary" "split/main/usr/bin/$CARCH-linux-gnu-$binary"
		done

		install -Dm755 "${PKGLUADIR}/files/c89" split/main/usr/bin/c89
		install -Dm755 "${PKGLUADIR}/files/c99" split/main/usr/bin/c99

		# The man pages need doxygen output, which is optional; a failed doc
		# build above leaves nothing to install.
		make -C "gcc-build/$CHOST/libstdc++-v3/doc" DESTDIR="$(pwd)/split/main" doc-install-man || true

		# Byte-compiling the gdb pretty printers is an optimisation only.
		python3 -m compileall "split/main/usr/share/gcc-${_pkgver%%.*}/" 2>/dev/null || true
		python3 -O -m compileall "split/main/usr/share/gcc-${_pkgver%%.*}/" 2>/dev/null || true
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

	-- gcc-libs is a metapackage: it only pulls in the runtime libraries.
	local env = { SUB = sub }
	cmd(
		[[
		mkdir -p "$ROOT"
		if [ "$SUB" != "gcc-libs" ] && [ -d "split/$SUB" ]; then
			cp -a "split/$SUB"/. "$ROOT/"
		fi
	]],
		{ check = true, env = env }
	)

	-- Every sub-package except the gcc-libs metapackage ships GCC code under
	-- GPL-3.0-or-later with the GCC Runtime Library Exception.
	if sub ~= "gcc-libs" then
		local src = "gcc-" .. version
		zlicense(src .. "/COPYING3")
		zlicense(src .. "/COPYING.RUNTIME", "RUNTIME.LIBRARY.EXCEPTION")
	end
end

function test()
	cmd(
		[[
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/gcc" --version
	]],
		{ check = true }
	)
	return true
end
