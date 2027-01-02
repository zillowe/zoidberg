local version = ZOI.VERSION or "16.2.0"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"c51c30ca7422d0cbecf504b2e0f33c3aca31e0f90a76b65217f465163fa6fa17b3f5de39e145c47e5bab90ac0ce7fff3b03c8d553ae36e01faaea5a50f8648d1"
-- Upstream signs releases (key 13975A70E63C361C73AE69EF6EEB81F8981C74C7, Richard
-- Biener, signing subkey 7F74F97C103468EE5D750B583AB00996FC26A641, listed in the
-- GNU keyring), but the key is only bound with SHA-1 self-signatures, which
-- Zoi's verifier rejects. The pinned hash matches Gentoo's Manifest for this
-- file (Gentoo verifies the signature); the pinned hash is the trust anchor.

-- As Arch Linux builds it (Arch builds the releases/gcc-16 branch at commit
-- d564253e; patches/0001 is that branch's 23 commits on the 16.2.0
-- release, so the sources are the same), with Arch's split and its
-- branch-prediction tuning patch, and these differences:
--   - no Ada or D front ends and no 32-bit (multilib) libraries;
--   - no three-stage bootstrap (Arch builds bootstrap-lto): gcc is built
--     once by the build root's gcc, which keeps the CI job within its time
--     limit;
--   - as Rocky Linux, the compiler's own programs are position-independent
--     and fully RELRO (--enable-host-pie, --enable-host-bind-now).
-- Rocky Linux's patches are for GCC 14 and Red Hat's own (annobin, its
-- multilib layout); not taken.

metadata({
	name = "gcc",
	repo = "core",
	version = version,
	revision = "8",
	-- No link-time optimisation, as Arch Linux (options=(!lto)).
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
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
		"c89",
		"c99",
		"g++",
		"gcc",
		"gcc-ar",
		"gcc-nm",
		"gcc-ranlib",
		"gcov",
		"gcov-dump",
		"gcov-tool",
	},
	-- cc and c++ can be Clang's too (@core/llvm); GCC is the default. Of go
	-- and gofmt, in gcc-go, Go's own (@core/go, priority 100) are.
	alternatives = {
		{ name = "cc", path = "${usrroot}/usr/bin/gcc", link = "${usrroot}/usr/bin/cc", priority = 100 },
		{ name = "c++", path = "${usrroot}/usr/bin/g++", link = "${usrroot}/usr/bin/c++", priority = 100 },
		{ name = "go", path = "${usrroot}/usr/bin/go-gcc", link = "${usrroot}/usr/bin/go", priority = 50 },
		{ name = "gofmt", path = "${usrroot}/usr/bin/gofmt-gcc", link = "${usrroot}/usr/bin/gofmt", priority = 50 },
	},
	-- Binaries of sub-packages other than the ones above.
	sub_bins = {
		dev = {},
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
			"go-gcc",
			"gofmt-gcc",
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
		-- Elsewhere these files come with the C++ compiler.
		dev = {
			commands = { "g++" },
			hints = { dnf = "gcc-c++", apt = "g++", pacman = "gcc", zypper = "gcc-c++" },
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
	-- dev has what every compiler links and compiles C and C++ with: the start
	-- files (crtbegin.o), libgcc, and libstdc++'s headers and static
	-- libraries. Clang (@core/llvm:clang) needs it, but not GCC's own programs
	-- and headers, which stay in main.
	sub_packages = {
		"main",
		"dev",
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
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/gcc/gcc-" .. version .. "/gcc-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/gcc/gcc-" .. version .. "/gcc-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/gcc/gcc-" .. version .. "/gcc-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/binutils",
					"zoi:@core/bison",
					-- the test suites (runtest, with expect)
					"zoi:@core/dejagnu",
					"zoi:@core/diffutils",
					"zoi:@core/doxygen",
					"zoi:@core/flex",
					"zoi:@core/gawk",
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
					"zoi:@core/gcc:dev",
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
			dev = {
				required = {
					-- with the C library's headers and start files, and
					-- through it the kernel's headers
					"zoi:@core/glibc",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/gcc:libatomic",
				},
				optional = {
					"zoi:@core/gdb: pretty printers for libstdc++",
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
					-- libgfortran.so.5 links libquadmath.so.0 (x86-64's
					-- REAL(16)), as Arch's gcc-libs ships them together
					"zoi:@core/gcc:libquadmath",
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

local src = "gcc-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			# Fixes from the releases/gcc-16 branch made after the release.
			patch -Np1 -i "$PKGLUADIR/patches/0001-backports-from-releases-gcc-16.patch"
			# As Arch Linux: x86_64 libraries in /usr/lib, not /usr/lib64.
			sed -i '/m64=/s/lib64/lib/' gcc/config/i386/t-linux64
			# Arch Linux's branch-prediction cost tuning.
			patch -Np1 -i "$PKGLUADIR/patches/tune_branch_prediction_cost.patch"
			cd ..
			mkdir -p gcc-build libgccjit-build
		]],
			{ SRC = src }
		)
	end)
end

function build()
	-- Built, installed and split once for all sub-packages, into split/<sub>.
	once.run("built", function()
		sh.run(
			[[
			CHOST="${CHOST:-x86_64-pc-linux-gnu}"
			CARCH="${CARCH:-x86_64}"
			_major="${VER%%.*}"
			_libdir="usr/lib/gcc/$CHOST/$_major"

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
				--enable-host-bind-now
				--enable-host-pie
				--enable-libstdcxx-backtrace
				--enable-link-serialization=1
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

			# As Arch Linux (its rationale: some of GCC's own sources do not
			# build with it).
			CFLAGS=${CFLAGS/-Werror=format-security/}
			CXXFLAGS=${CXXFLAGS/-Werror=format-security/}

			cd gcc-build
			"../$SRC/configure" \
				--enable-languages=c,c++,fortran,go,lto,m2,objc,obj-c++,rust,cobol \
				--disable-bootstrap \
				"${_confflags[@]}"
			make -O -j"$(nproc)" LDFLAGS_FOR_TARGET="${LDFLAGS:-}"
			# libstdc++'s manual pages (doxygen), as Arch Linux.
			make -O -C "$CHOST/libstdc++-v3/doc" doc-man-doxygen
			cd ..

			# libgccjit on its own, as Arch Linux: --enable-host-shared slows
			# every compiler, so only the JIT is built with it.
			cd libgccjit-build
			"../$SRC/configure" \
				--enable-languages=jit \
				--disable-bootstrap \
				--enable-host-shared \
				"${_confflags[@]}"
			make -O -j"$(nproc)" all-gcc
			cp -a gcc/libgccjit.so* ../gcc-build/gcc/
			cd ..

			# Install everything once, then pick each sub-package's files out
			# of it, as Arch Linux's _pick; what remains is the gcc package.
			SPLIT_ROOT="$PWD/split_root"
			SPLIT_DIR="$PWD/split"
			rm -rf "$SPLIT_ROOT" "$SPLIT_DIR"
			mkdir -p "$SPLIT_ROOT" "$SPLIT_DIR"
			make -C gcc-build DESTDIR="$SPLIT_ROOT" install
			make -C gcc-build/gcc DESTDIR="$SPLIT_ROOT" jit.install-common jit.install-info

			_pick() {
				local p="$1"; shift
				for f in "$@"; do
					[ -e "$f" ] || [ -L "$f" ] || continue
					local d="$SPLIT_DIR/$p/$f"
					mkdir -p "$(dirname "$d")"
					mv "$f" "$d"
					rmdir -p --ignore-fail-on-non-empty "$(dirname "$f")" 2>/dev/null || true
				done
			}

			(
				cd "$SPLIT_ROOT"

				# Internal *.so links, so that linking stays shared where a
				# static library is also shipped in the internal libdir.
				for _so in libatomic.so libstdc++.so; do
					mkdir -p "$_libdir"
					[ -f "usr/lib/$_so" ] && ln -sf "../../../$_so" "$_libdir/$_so"
				done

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
				_pick gcc-go usr/lib/go usr/lib/libgo.a usr/lib/libgobegin.a usr/lib/libgolibbegin.a
				_pick gcc-go usr/share/info/gccgo.info usr/share/man/man1/gccgo.1 usr/share/man/man1/go.1 usr/share/man/man1/gofmt.1

				_pick gcc-m2 usr/bin/gm2 usr/bin/*-gm2 $_libdir/cc1gm2 usr/share/info/m2.info usr/share/man/man1/gm2.1

				_pick gcc-objc $_libdir/include/objc $_libdir/cc1obj*

				_pick gcc-rust usr/bin/gccrs usr/bin/*-gccrs $_libdir/crab1

				_pick libasan usr/lib/libasan.*
				_pick libatomic usr/lib/libatomic.so* $_libdir/libatomic.so
				_pick libgcc usr/lib/libgcc_s.so.*
				_pick libgccjit usr/include/libgccjit* usr/lib/libgccjit.* usr/share/info/libgccjit.info
				_pick libgcobol usr/lib/libgcobol.*
				_pick libgfortran usr/lib/libgfortran.*
				_pick libgm2 $_libdir/m2 usr/lib/libm2*
				_pick libgo usr/lib/libgo.so*
				_pick libgomp usr/lib/libgomp.* usr/share/info/libgomp.info
				_pick libhwasan usr/lib/libhwasan.*
				_pick libitm usr/lib/libitm.* usr/share/info/libitm.info
				_pick liblsan usr/lib/liblsan.*
				_pick libobjc usr/lib/libobjc.*
				_pick libquadmath usr/lib/libquadmath.* usr/share/info/libquadmath.info
				_pick libstdc++ usr/lib/libstdc++.so* usr/share/locale/*/LC_MESSAGES/libstdc++.mo
				_pick libtsan usr/lib/libtsan.*
				_pick libubsan usr/lib/libubsan.*
				_pick lto-dump usr/bin/lto-dump usr/share/man/man1/lto-dump.1

				# Into the internal libdir, as Arch Linux.
				for f in usr/lib/libgcc_s.so usr/lib/libgcc_s_asneeded.so \
					usr/lib/libatomic.a usr/lib/libatomic_asneeded.a usr/lib/libatomic_asneeded.so \
					usr/lib/*_preinit.o usr/lib/*.spec \
					usr/lib/libstdc++.a usr/lib/libstdc++exp.a usr/lib/libstdc++fs.a usr/lib/libsupc++.a; do
					[ -e "$f" ] || [ -L "$f" ] || continue
					mv "$f" "$_libdir/"
				done
				# The C++ standard library modules manifest, as Arch Linux
				# (its work item 49): beside the libraries it describes, with
				# its source paths pointing at the installed headers.
				if [ -f usr/lib/libstdc++.modules.json ]; then
					mv usr/lib/libstdc++.modules.json "$_libdir/"
					sed -i '/source-path/s|\.\./include|/usr/include|' "$_libdir/libstdc++.modules.json"
				fi
			)

			# go and gofmt are alternatives (see metadata()), so GCC's have
			# names of their own, and so do their manual pages.
			for name in go gofmt; do
				mv "$SPLIT_DIR/gcc-go/usr/bin/$name" "$SPLIT_DIR/gcc-go/usr/bin/$name-gcc"
				mv "$SPLIT_DIR/gcc-go/usr/share/man/man1/$name.1" \
					"$SPLIT_DIR/gcc-go/usr/share/man/man1/$name-gcc.1"
			done

			# What other compilers need too. Clang finds a GCC installation by
			# its crtbegin.o, and libstdc++'s headers relative to that.
			(
				cd "$SPLIT_ROOT"
				_pick dev $_libdir/crt*.o $_libdir/libgcc.a $_libdir/libgcc_eh.a
				_pick dev $_libdir/libgcc_s.so $_libdir/libgcc_s_asneeded.so
				_pick dev $_libdir/libatomic.a $_libdir/libatomic_asneeded.a $_libdir/libatomic_asneeded.so
				_pick dev $_libdir/libstdc++* $_libdir/libsupc++.a
				_pick dev usr/include/c++
				_pick dev usr/lib/libstdc++*.la usr/lib/libsupc++.la usr/lib/libatomic.la
				# The libstdc++ gdb pretty printers.
				_pick dev usr/share/gcc-$_major
			)

			# Sub-package specifics, as Arch Linux.
			ln -sf gfortran "$SPLIT_DIR/gcc-fortran/usr/bin/f95"
			mv "$SPLIT_DIR/gcc-fortran/usr/lib/libgfortran.spec" "$SPLIT_DIR/gcc-fortran/$_libdir/"
			mv "$SPLIT_DIR/gcc-gcobol/usr/lib/libgcobol.spec" "$SPLIT_DIR/gcc-gcobol/$_libdir/"

			# What remains is the gcc package.
			mkdir -p "$SPLIT_DIR/main"
			cp -a "$SPLIT_ROOT"/. "$SPLIT_DIR/main/"
			M="$SPLIT_DIR/main"
			mkdir -p "$SPLIT_DIR/dev/usr/share/gdb/auto-load/usr/lib" "$M/usr/lib/bfd-plugins"
			mv "$SPLIT_DIR"/libstdc++/usr/lib/libstdc++.so.*-gdb.py \
				"$SPLIT_DIR/dev/usr/share/gdb/auto-load/usr/lib/"
			ln -sf "/$_libdir/liblto_plugin.so" "$M/usr/lib/bfd-plugins/liblto_plugin.so"
			# cc and c++ are alternatives (see metadata()), so no files here.
			rm -f "$M/usr/bin/cc" "$M/usr/bin/c++"
			# cc-rs expects the <arch>-linux-gnu-* names.
			for binary in g++ gcc gcc-ar gcc-nm gcc-ranlib; do
				ln -sf "/usr/bin/$binary" "$M/usr/bin/$CARCH-linux-gnu-$binary"
			done
			ln -sf /usr/bin/g++ "$M/usr/bin/$CARCH-linux-gnu-c++"
			# POSIX c89 and c99 launchers (files/, Arch Linux's).
			install -Dm755 "$PKGLUADIR/files/c89" "$M/usr/bin/c89"
			install -Dm755 "$PKGLUADIR/files/c99" "$M/usr/bin/c99"
			make -C "gcc-build/$CHOST/libstdc++-v3/doc" DESTDIR="$M" doc-install-man
			# The libstdc++ gdb pretty printers, byte-compiled.
			python3 -m compileall "$SPLIT_DIR/dev/usr/share/gcc-$_major/"
			python3 -O -m compileall "$SPLIT_DIR/dev/usr/share/gcc-$_major/"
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
	-- gcc-libs is a metapackage: it only pulls in the runtime libraries.
	if sub ~= "gcc-libs" then
		sh.run([[cp -a "split/$SUB"/. "$ROOT/"]], { SUB = sub })
		-- GCC's code is GPL-3.0-or-later with the GCC Runtime Library
		-- Exception.
		zlicense(src .. "/COPYING3")
		zlicense(src .. "/COPYING.RUNTIME", "RUNTIME.LIBRARY.EXCEPTION")
	end
end

-- The share of a suite's tests that may fail (FAIL, XPASS, UNRESOLVED)
-- before test() fails. GCC's test suites always have some failures that
-- depend on the build machine (Arch Linux and Rocky Linux run them and
-- ignore every failure); one in two hundred catches a broken compiler
-- without failing on those.
local max_failure_ratio = 0.005

function test(args)
	local sub = (args and args.sub) or "main"
	if sub ~= "main" then
		-- Each library sub-package is exercised by the main package's
		-- tests below; here, that it has files.
		if sub ~= "gcc-libs" then
			sh.run([[test -n "$(find "$ROOT" -type f -o -type l | head -1)"]])
		end
		if sub == "dev" then
			-- What a compiler other than GCC needs, and none of GCC's own
			-- programs. (@core/llvm:clang's test links with these.)
			sh.run(
				[[
				lib="$ROOT/usr/lib/gcc/x86_64-pc-linux-gnu/${VER%%.*}"
				inc="$ROOT/usr/include/c++/${VER%%.*}"
				for f in "$lib/crtbegin.o" "$lib/crtbeginS.o" "$lib/crtbeginT.o" "$lib/crtend.o" \
					"$lib/crtendS.o" "$lib/libgcc.a" "$lib/libgcc_eh.a" "$lib/libgcc_s.so" \
					"$lib/libstdc++.a" "$lib/libsupc++.a" "$lib/libatomic.a" \
					"$lib/libstdc++.modules.json" "$inc/vector" \
					"$inc/x86_64-pc-linux-gnu/bits/c++config.h"; do
					test -f "$f"
				done
				test -L "$lib/libstdc++.so"
				test ! -e "$ROOT/usr/bin"
				test ! -e "$lib/include"
				found="$(find "$ROOT/usr/lib" \( -name 'cc1*' -o -name collect2 -o -name 'lto*' \))"
				if [ -n "$found" ]; then
					echo "belongs to gcc:main: $found" >&2
					exit 1
				fi
			]],
				{ VER = version }
			)
		end
		if sub == "gcc-go" then
			sh.run([[
				test -x "$ROOT/usr/bin/go-gcc"
				test -x "$ROOT/usr/bin/gofmt-gcc"
				test ! -e "$ROOT/usr/bin/go"
				test ! -e "$ROOT/usr/bin/gofmt"
				test -f "$ROOT/usr/share/man/man1/go-gcc.1"
				test ! -e "$ROOT/usr/share/man/man1/go.1"
			]])
		end
		return true
	end

	-- The commands that are alternatives are links to these programs.
	sh.run([[
		test -x "$ROOT/usr/bin/gcc"
		test -x "$ROOT/usr/bin/g++"
		# These are in dev.
		test ! -e "$ROOT/usr/include/c++"
		test -z "$(find "$ROOT/usr/lib/gcc" -name 'crt*.o' -o -name libgcc.a)"
		for command in cc c++; do
			if [ -e "$ROOT/usr/bin/$command" ] || [ -L "$ROOT/usr/bin/$command" ]; then
				echo "/usr/bin/$command must be left to the alternatives" >&2
				exit 1
			fi
		done
	]])

	-- Upstream's test suites, a representative part of them: the full
	-- `make check` of every language takes far longer than a CI job may
	-- run (Arch Linux runs it all and ignores its failures). Here: the C
	-- torture tests compiled and run at every optimisation level and the
	-- C dg tests (the bulk of the C compiler's tests), the old C++ tests
	-- (old-deja), the Fortran torture tests, libstdc++'s container tests,
	-- and libatomic's. Each suite must run, and at most max_failure_ratio
	-- of its results may be failures; the summary is printed either way.
	sh.run(
		[[
		cd gcc-build
		run() { make -O -k -j"$(nproc)" "$@" || true; }
		run check-gcc-c RUNTESTFLAGS="execute.exp dg.exp"
		run check-gcc-c++ RUNTESTFLAGS="old-deja.exp"
		run check-gcc-fortran RUNTESTFLAGS="execute.exp"
		run check-target-libstdc++-v3 RUNTESTFLAGS="conformance.exp=23_containers/*"
		run check-target-libatomic
		"../$SRC/contrib/test_summary" | sed -n '/^Native configuration/,/^Compiler version/p'

		status=0
		for sum in gcc/testsuite/gcc/gcc.sum gcc/testsuite/g++/g++.sum gcc/testsuite/gfortran/gfortran.sum \
			x86_64-pc-linux-gnu/libstdc++-v3/testsuite/libstdc++.sum \
			x86_64-pc-linux-gnu/libatomic/testsuite/libatomic.sum; do
			if ! [ -f "$sum" ]; then
				echo "missing test summary: $sum" >&2
				status=1
				continue
			fi
			pass=$(grep -c '^PASS: ' "$sum" || true)
			fail=$(grep -cE '^(FAIL|XPASS|UNRESOLVED): ' "$sum" || true)
			echo "$sum: $pass passed, $fail failed"
			grep -E '^(FAIL|XPASS|UNRESOLVED): ' "$sum" | head -50 || true
			if [ "$pass" -eq 0 ] || awk -v p="$pass" -v f="$fail" -v r="$RATIO" 'BEGIN { exit !(f > r * (p + f)) }'; then
				echo "too many failures in $sum" >&2
				status=1
			fi
		done
		exit "$status"
	]],
		{ SRC = src, RATIO = tostring(max_failure_ratio) }
	)

	-- Then the staged compilers, from all sub-packages put together in a
	-- scratch root: C and C++ programs (with the C++23 standard library),
	-- Fortran, OpenMP, AddressSanitizer catching an overflow, LTO through
	-- gcc-ar, and the c99 launcher.
	sh.run(
		[[
		w="$(mktemp -d "$PWD/gcc-test.XXXXXX")"
		r="$w/root"
		mkdir -p "$r"
		for d in split/*/; do cp -a "$d". "$r/"; done
		export PATH="$r/usr/bin:$PATH" LD_LIBRARY_PATH="$r/usr/lib"
		cd "$w"
		# The branch's commits raise the version (16.2.1 on 16.2.0).
		gcc --version | grep -F "$(cat "../$SRC/gcc/BASE-VER")"

		printf '#include <stdio.h>\nint main(void) { printf("%%d\\n", 6 * 7); return 0; }\n' > c.c
		gcc -O2 c.c -o c && test "$(./c)" = 42
		readelf -h c | grep -q 'DYN'

		cat > cxx.cpp <<'CPP'
#include <algorithm>
#include <format>
#include <print>
#include <ranges>
#include <vector>
int main()
{
	std::vector<int> v{3, 1, 2};
	std::ranges::sort(v);
	std::println("{}", std::format("{}{}{}", v[0], v[1], v[2]));
}
CPP
		g++ -std=c++23 -O2 cxx.cpp -o cxx && test "$(./cxx)" = 123

		printf 'program p\n  print "(i0)", sum([1, 2, 3])\nend program p\n' > f.f90
		gfortran f.f90 -o f && test "$(./f)" = 6

		printf '#include <stdio.h>\n#include <omp.h>\nint main(void) { int n = 0;\n#pragma omp parallel reduction(+:n) num_threads(4)\nn += 1;\nprintf("%%d\\n", n); return 0; }\n' > omp.c
		gcc -fopenmp omp.c -o omp && test "$(./omp)" = 4

		printf 'int main(void) { int a[4]; volatile int i = 4; return a[i]; }\n' > asan.c
		gcc -fsanitize=address -g asan.c -o asan
		if ./asan 2> asan.log; then echo "ASan missed an overflow" >&2; exit 1; fi
		grep -q 'stack-buffer-overflow' asan.log

		printf 'int twice(int x) { return 2 * x; }\n' > lib.c
		printf 'int twice(int);\nint main(void) { return twice(21) == 42 ? 0 : 1; }\n' > main.c
		gcc -flto -O2 -c lib.c main.c
		gcc-ar rcs liblto.a lib.o
		gcc -flto -O2 main.o liblto.a -o lto && ./lto

		c99 -o c99test c.c && test "$(./c99test)" = 42
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ SRC = src }
	)
	return true
end
