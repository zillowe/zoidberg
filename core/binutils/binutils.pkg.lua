-- Toolchain build order: linux-api-headers -> glibc -> binutils -> gcc -> glibc -> binutils -> gcc
local version = ZOI.VERSION or "2.47"
local sh = REQUIRE("sh")
local sha512 =
	"3126a1064374d8da40d4d70630c204ed1e75d542c447d53fca9778c7ceff095c28e9b445e15a313fef9729082d7966471ee6b5b715d479aa6d568528743e1d98"
-- Upstream signs releases (key 3A24BC1E8FB409FA9F14371813FCEF89DD9E3C4F, Nick
-- Clifton, listed in the GNU keyring and Arch Linux's validpgpkeys), but the
-- key is only bound with SHA-1 self-signatures, which Zoi's verifier rejects.
-- The pinned hash matches Gentoo's Manifest for this file (Gentoo verifies the
-- signature); the pinned hash is the trust anchor.

-- As Arch Linux builds it: its options (with the debuginfod client, as Arch
-- and Rocky Linux), libiberty's PIC archive, and libbfd and libopcodes
-- linked statically by other programs (their .so are linker scripts). Not
-- gold, which upstream no longer ships in its release tarballs. One
-- package, as Arch: Rocky's binutils-devel and binutils-gprofng split
-- would change what every dependent installs.

metadata({
	name = "binutils",
	repo = "core",
	version = version,
	revision = "6",
	debug = { sub_package = true },
	description = "A set of programs to assemble and manipulate binary and object files",
	website = "https://www.gnu.org/software/binutils/",
	license = "GPL-2.0-or-later AND GPL-3.0-or-later AND LGPL-2.0-or-later AND LGPL-3.0-or-later AND GFDL-1.3-only AND FSFAP",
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
		"addr2line",
		"ar",
		"as",
		"c++filt",
		"elfedit",
		"gp-archive",
		"gp-collect-app",
		"gp-display-html",
		"gp-display-src",
		"gp-display-text",
		"gprof",
		"gprofng",
		"ld",
		"ld.bfd",
		"nm",
		"objcopy",
		"objdump",
		"ranlib",
		"readelf",
		"size",
		"strings",
		"strip",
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
	compat = {
		libs = { "libctf-nobfd.so.0", "libctf.so.0", "libgprofng.so.0", "libsframe.so.3" },
		hints = { dnf = "binutils binutils-gprofng", pacman = "binutils" },
	},
	zsa = false,
	backup = {
		"${usrroot}/etc/gprofng.rc",
	},
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/binutils/binutils-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/binutils/binutils-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/binutils/binutils-" .. version .. ".tar.xz",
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
					"zoi:@core/bison",
					-- the gas, ld and binutils test suites (runtest, with
					-- expect, and bc for some ld tests)
					"zoi:@core/bc",
					"zoi:@core/dejagnu",
					"zoi:@core/elfutils:libelf",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/jansson",
					"zoi:@core/make",
					"zoi:@core/texinfo",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			-- libdebuginfod, which fetches debugging information for
			-- objdump, readelf and addr2line.
			"zoi:@core/elfutils:libelf",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/jansson",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
		},
	},
})

local src = "binutils-" .. version

function prepare()
	sh.run([[mkdir -p binutils-build]])
end

function build()
	-- Arch Linux's options: CET, IBT/SHSTK-marked and non-executable stacks,
	-- RELRO and new dtags by default, deterministic archives, JSON in ld
	-- (jansson, for --package-metadata), the PE and BPF targets besides
	-- x86-64, and a PGO and LTO build of the tools.
	sh.run(
		[[
		cd binutils-build
		"../$SRC/configure" \
			--prefix=/usr \
			--sysconfdir=/etc \
			--with-lib-path=/usr/lib:/usr/local/lib \
			--with-bugurl=https://gitlab.com/zillowe/zillwen/zusty/zoidberg/-/issues \
			--enable-cet \
			--enable-colored-disassembly \
			--enable-default-execstack=no \
			--enable-deterministic-archives \
			--enable-install-libiberty \
			--enable-jansson \
			--enable-ld=default \
			--enable-new-dtags \
			--enable-pgo-build=lto \
			--enable-plugins \
			--enable-relro \
			--enable-shared \
			--enable-targets=x86_64-pep,bpf-unknown-none \
			--enable-threads \
			--disable-gdb \
			--disable-gdbserver \
			--disable-libdecnumber \
			--disable-readline \
			--disable-sim \
			--disable-werror \
			--with-debuginfod \
			--with-pic \
			--with-system-zlib
		make -O -j"$(nproc)" tooldir=/usr

		# The FSF All Permissive License of some linker scripts.
		tail -n 5 "../$SRC/ld/scripttempl/README" > FSFAP
	]],
		{ SRC = src }
	)
end

function package()
	sh.run([[
		cd binutils-build
		make DESTDIR="$ROOT" tooldir=/usr install

		# The PIC version of libiberty, for shared objects.
		install -m644 libiberty/pic/libiberty.a "$ROOT/usr/lib"

		# The manuals of tools for Windows targets that are not built.
		rm -f "$ROOT"/usr/share/man/man1/dlltool* "$ROOT"/usr/share/man/man1/windres* "$ROOT"/usr/share/man/man1/windmc*

		# libbfd and libopcodes have no stable ABI: other programs link
		# them statically, through linker scripts in place of the .so links.
		rm -f "$ROOT/usr/lib/libbfd.so" "$ROOT/usr/lib/libopcodes.so"
		cat > "$ROOT/usr/lib/libbfd.so" <<'EOS'
/* GNU ld script */

INPUT( /usr/lib/libbfd.a -lsframe -liberty -lz -lzstd -ldl )
EOS
		cat > "$ROOT/usr/lib/libopcodes.so" <<'EOS'
/* GNU ld script */

INPUT( /usr/lib/libopcodes.a -lbfd )
EOS
	]])
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LIB")
	zlicense(src .. "/COPYING3")
	zlicense(src .. "/COPYING3.LIB")
	zlicense("binutils-build/FSFAP")
end

-- Failures of upstream's tests that are expected in Zoidberg's build
-- sandbox, each with the reason, as "suite: test name" (the text after
-- FAIL: in the suite's .sum file). Any other failure fails the build.
local known_test_failures = {}

function test()
	-- Upstream's gas, binutils and ld test suites (DejaGnu), as Fedora
	-- runs them, with the flags Arch Linux gives them: the ld tests build
	-- programs with -g and expect neither PIE nor PIC by default. Fedora
	-- fails its build on any failure, Arch Linux ignores them; here the
	-- failures listed in known_test_failures (above, with their reasons)
	-- are allowed, any other fails the build. libiberty's own tests run
	-- too.
	sh.run(
		[[
		cd binutils-build
		make -O -k -j"$(nproc)" check-gas check-binutils check-ld \
			CFLAGS_FOR_TARGET="-O2 -g" \
			CXXFLAGS="-O2 -no-pie -fno-PIC" \
			CFLAGS="-O2 -no-pie" \
			LDFLAGS="" < /dev/null || true
		make -C libiberty check

		printf '%s\n' "$KNOWN" > known-failures.txt
		status=0
		for suite in gas/testsuite/gas binutils/binutils ld/ld; do
			sum="$suite.sum"
			name="$(basename "$suite")"
			if ! [ -f "$sum" ] || ! grep -q '^# of expected passes' "$sum"; then
				echo "The $name test suite did not run." >&2
				status=1
				continue
			fi
			sed -n '/=== .* Summary ===/,$p' "$sum"
			grep -E '^(FAIL|XPASS|ERROR|UNRESOLVED): ' "$sum" | sed "s|^[A-Z]*: |$name: |" |
				sort -u > "$name.failures"
			if grep -vxF -f known-failures.txt "$name.failures" > "$name.unexpected"; then
				echo "Unexpected $name test failures:" >&2
				cat "$name.unexpected" >&2
				status=1
			fi
		done
		exit "$status"
	]],
		{ KNOWN = table.concat(known_test_failures, "\n") }
	)
	-- Then the staged tools build, inspect and run a program: as
	-- assembles it, ld links it (never with an executable stack), it exits
	-- as written, and nm, objdump, readelf, ar (deterministic), strip and
	-- c++filt work on it.
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		b="$ROOT/usr/bin"
		"$b/ld" --version | grep -F "$VER"
		"$b/as" --version | grep -F "$VER"
		w="$(mktemp -d "$PWD/binutils-test.XXXXXX")"
		cd "$w"
		cat > exit42.s <<'S'
	.globl _start
	.text
_start:
	mov $60, %eax
	mov $42, %edi
	syscall
S
		"$b/as" -o exit42.o exit42.s
		"$b/nm" exit42.o | grep -q ' T _start$'
		"$b/ld" -o exit42 exit42.o
		status=0
		./exit42 || status=$?
		test "$status" = 42
		"$b/readelf" -h exit42 | grep -q 'Type: *EXEC'
		if "$b/readelf" -lW exit42 | grep GNU_STACK | grep -q RWE; then
			echo "ld made the stack executable" >&2
			exit 1
		fi
		"$b/objdump" -d exit42 | grep -q syscall
		"$b/ar" rcs libexit42.a exit42.o
		TZ=UTC "$b/ar" tv libexit42.a | grep -q ' 0/0 .* Jan  1 00:00 1970 exit42.o$'
		"$b/strip" exit42
		if "$b/nm" exit42 2>/dev/null | grep -q _start; then
			echo "strip left the symbol table" >&2
			exit 1
		fi
		test "$("$b/c++filt" _ZN3foo3barEv)" = "foo::bar()"
		grep -q 'INPUT( /usr/lib/libbfd.a' "$ROOT/usr/lib/libbfd.so"
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
