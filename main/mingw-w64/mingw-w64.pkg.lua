local version = ZOI.VERSION or "14.0.0"
local sh = REQUIRE("sh")
-- The GNU toolchain that builds programs for 64-bit Windows on Linux:
-- binutils, the mingw-w64 headers, C runtime and winpthreads, and GCC for C
-- and C++, all for x86_64-w64-mingw32. The version is mingw-w64's.
--
-- One recipe, unlike Arch Linux's five and Debian's four: they need each
-- other in a circle (GCC's libraries need the C runtime, which needs GCC),
-- which build() goes through in order.
--
-- GCC and binutils are the versions and files of @core/gcc and
-- @core/binutils; keep them the same (and raise the revision here). GCC is
-- the plain release, without @core/gcc's patches, as Arch Linux's.
local gcc_version = "16.2.0"
local binutils_version = "2.47"
local sha512 = {
	-- As in core/binutils and core/gcc, which say where they are from.
	binutils = "3126a1064374d8da40d4d70630c204ed1e75d542c447d53fca9778c7ceff095c28e9b445e15a313fef9729082d7966471ee6b5b715d479aa6d568528743e1d98",
	gcc = "c51c30ca7422d0cbecf504b2e0f33c3aca31e0f90a76b65217f465163fa6fa17b3f5de39e145c47e5bab90ac0ce7fff3b03c8d553ae36e01faaea5a50f8648d1",
	-- Matches Arch Linux's sha512sums. The release's signature by JonY (key
	-- CAF5641F74F7DFBA88AE205693BDB53CD4EBC740, in Arch's validpgpkeys) was
	-- checked against this file; the key has expired since.
	mingw = "17378a0e2abbbb688468a78cb0ba261f9001a1bc6e7d0270c24c4b8b13e5c6513e8fb8e617d08102fbc772c288ad81ec3a43ca756ed28f17cc5543f717a8bb6d",
}

-- With Arch Linux's options: POSIX threads (std::thread, through
-- winpthreads), SEH exceptions, native thread-local storage, and the
-- Universal C Runtime, mingw-w64's default (Windows 10 and later have it;
-- Debian and Fedora still use the older msvcrt.dll). Not built: 32-bit
-- Windows, and Ada, Fortran and Objective-C.
--
-- What runs on Windows is compiled with -O2 alone: Zoi's hardening flags
-- are for ELF, and link-time optimisation would leave GCC's own data in
-- the static libraries.

metadata({
	name = "mingw-w64",
	repo = "main",
	version = version,
	revision = "1",
	-- No link-time optimisation of the toolchain, as @core/gcc.
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects", "-Werror=format-security" } },
		cxxflags = { remove = { "-flto=auto", "-ffat-lto-objects", "-Werror=format-security" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	-- The libraries are Windows', which the system's strip is not for:
	-- build() leaves no debugging information in them.
	debug = {
		exclude = {
			"usr/x86_64-w64-mingw32/lib/**",
			"usr/lib/gcc/x86_64-w64-mingw32/**/*.a",
			"usr/lib/gcc/x86_64-w64-mingw32/**/*.o",
		},
	},
	description = "GCC toolchain that builds 64-bit Windows programs (x86_64-w64-mingw32)",
	website = "https://www.mingw-w64.org/",
	git = "https://git.code.sf.net/p/mingw-w64/mingw-w64",
	license = "ZPL-2.1 AND MIT AND BSD-3-Clause AND LGPL-2.1-or-later AND GPL-3.0-or-later WITH GCC-exception-3.1 AND GPL-3.0-or-later AND LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The mingw-w64 project and the Free Software Foundation",
		website = "https://www.mingw-w64.org/",
	},
	bins = {
		"x86_64-w64-mingw32-addr2line",
		"x86_64-w64-mingw32-ar",
		"x86_64-w64-mingw32-as",
		"x86_64-w64-mingw32-c++",
		"x86_64-w64-mingw32-c++filt",
		"x86_64-w64-mingw32-cc",
		"x86_64-w64-mingw32-cpp",
		"x86_64-w64-mingw32-dlltool",
		"x86_64-w64-mingw32-dllwrap",
		"x86_64-w64-mingw32-elfedit",
		"x86_64-w64-mingw32-g++",
		"x86_64-w64-mingw32-gcc",
		"x86_64-w64-mingw32-gcc-ar",
		"x86_64-w64-mingw32-gcc-nm",
		"x86_64-w64-mingw32-gcc-ranlib",
		"x86_64-w64-mingw32-gcov",
		"x86_64-w64-mingw32-gcov-dump",
		"x86_64-w64-mingw32-gcov-tool",
		"x86_64-w64-mingw32-gprof",
		"x86_64-w64-mingw32-ld",
		"x86_64-w64-mingw32-ld.bfd",
		"x86_64-w64-mingw32-lto-dump",
		"x86_64-w64-mingw32-nm",
		"x86_64-w64-mingw32-objcopy",
		"x86_64-w64-mingw32-objdump",
		"x86_64-w64-mingw32-ranlib",
		"x86_64-w64-mingw32-readelf",
		"x86_64-w64-mingw32-size",
		"x86_64-w64-mingw32-strings",
		"x86_64-w64-mingw32-strip",
		"x86_64-w64-mingw32-windmc",
		"x86_64-w64-mingw32-windres",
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
	-- On other systems the host's own packages stand in for this one.
	compat = {
		commands = { "x86_64-w64-mingw32-gcc", "x86_64-w64-mingw32-g++" },
		hints = {
			dnf = "mingw64-gcc-c++ mingw64-winpthreads-static",
			pacman = "mingw-w64-gcc",
			apt = "g++-mingw-w64-x86-64-posix",
		},
	},
	zsa = false,
	tags = { "windows", "compiler", "cross-compiler", "gcc", "toolchain" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/binutils/binutils-" .. binutils_version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/binutils/binutils-" .. binutils_version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/binutils/binutils-" .. binutils_version .. ".tar.xz",
			},
			sha512 = sha512.binutils,
		},
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/gcc/gcc-" .. gcc_version .. "/gcc-" .. gcc_version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/gcc/gcc-" .. gcc_version .. "/gcc-" .. gcc_version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/gcc/gcc-" .. gcc_version .. "/gcc-" .. gcc_version .. ".tar.xz",
			},
			sha512 = sha512.gcc,
		},
		{
			url = "https://downloads.sourceforge.net/project/mingw-w64/mingw-w64/mingw-w64-release/mingw-w64-v"
				.. version
				.. ".tar.bz2",
			sha512 = sha512.mingw,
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
					"zoi:@core/diffutils",
					"zoi:@core/flex",
					"zoi:@core/gawk",
					"zoi:@core/gcc",
					"zoi:@core/gmp",
					"zoi:@core/libisl",
					"zoi:@core/libmpc",
					"zoi:@core/make",
					"zoi:@core/mpfr",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/sed",
					"zoi:@core/texinfo",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/gmp",
			"zoi:@core/libisl",
			"zoi:@core/libmpc",
			"zoi:@core/mpfr",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
		},
	},
	-- Clang, whose libclang bindgen reads Windows' headers with.
	test = {
		required = {
			"zoi:@core/gmp",
			"zoi:@core/libisl",
			"zoi:@core/libmpc",
			"zoi:@core/llvm:clang",
			"zoi:@core/mpfr",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
		},
	},
})

-- TARGET_FLAGS: the only flags what runs on Windows is compiled with (the
-- second one keeps the build directory out of it).
local env = {
	T = "x86_64-w64-mingw32",
	GCC = "gcc-" .. gcc_version,
	BINUTILS = "binutils-" .. binutils_version,
	MINGW = "mingw-w64-v" .. version,
}

function prepare()
	-- As Arch Linux: libbacktrace's mmapio.c does not declare getpagesize
	-- for Windows, a warning its configure script makes an error.
	sh.run([[sed -i 's|-Werror||g' "$GCC/libbacktrace/configure"]], env)
end

function build()
	-- Everything is installed below stage/, in the paths it will have, and
	-- the compilers find the headers and libraries there through sysroot/
	-- (GCC looks for a Windows system in <sysroot>/mingw). Nothing is read
	-- from or written to the build machine's /usr/x86_64-w64-mingw32.
	sh.run(
		[[
		mkdir -p stage sysroot
		stage="$PWD/stage"
		ln -sfn "$stage/usr/$T" sysroot/mingw
		mkdir -p "$stage/usr/$T"
		export PATH="$stage/usr/bin:$PATH"

		echo "== binutils"
		mkdir -p build-binutils
		(
			cd build-binutils
			"../$BINUTILS/configure" \
				--prefix=/usr \
				--libdir=/usr/lib \
				--target="$T" \
				--with-sysroot="/usr/$T" \
				--with-bugurl=https://gitlab.com/zillowe/zillwen/zusty/zoidberg/-/issues \
				--enable-deterministic-archives \
				--enable-lto \
				--enable-plugins \
				--disable-gdb \
				--disable-gdbserver \
				--disable-gprofng \
				--disable-install-libbfd \
				--disable-install-libiberty \
				--disable-multilib \
				--disable-nls \
				--disable-shared \
				--disable-sim \
				--disable-werror \
				--with-system-zlib \
				--with-zstd \
				--without-debuginfod \
				--without-msgpack
			make -O -j"$(nproc)"
			make DESTDIR="$stage" install
		)
	]],
		env
	)

	sh.run(
		[[
		stage="$PWD/stage"
		export PATH="$stage/usr/bin:$PATH"

		echo "== headers"
		mkdir -p build-headers
		(
			unset CFLAGS CXXFLAGS CPPFLAGS LDFLAGS
			cd build-headers
			"../$MINGW/mingw-w64-headers/configure" --prefix="/usr/$T" --host="$T" --enable-sdk=all
			make DESTDIR="$stage" install
		)

		# A C compiler with only a static libgcc, which needs no C runtime. It
		# builds the runtime and is not packaged.
		echo "== first GCC"
		mkdir -p build-gcc1
		(
			export CFLAGS_FOR_TARGET="-O2" CXXFLAGS_FOR_TARGET="-O2" LDFLAGS_FOR_TARGET=
			cd build-gcc1
			"../$GCC/configure" \
				--prefix="$PWD/../gcc1" \
				--target="$T" \
				--with-sysroot="$PWD/../sysroot" \
				--with-as="$stage/usr/bin/$T-as" \
				--with-ld="$stage/usr/bin/$T-ld" \
				--with-system-zlib \
				--enable-checking=release \
				--enable-languages=c \
				--enable-tls \
				--disable-bootstrap \
				--disable-libatomic \
				--disable-libcc1 \
				--disable-libgomp \
				--disable-libquadmath \
				--disable-libssp \
				--disable-libstdcxx \
				--disable-lto \
				--disable-multilib \
				--disable-nls \
				--disable-plugin \
				--disable-shared \
				--disable-sjlj-exceptions \
				--disable-threads \
				--disable-werror
			make -O -j"$(nproc)" LDFLAGS_FOR_TARGET= all-gcc all-target-libgcc
			make install-gcc install-target-libgcc
		)
	]],
		env
	)

	sh.run(
		[[
		stage="$PWD/stage"
		export PATH="$PWD/gcc1/bin:$stage/usr/bin:$PATH"
		# The build machine's flags are not for Windows.
		unset CPPFLAGS LDFLAGS
		export CFLAGS="-O2 -ffile-prefix-map=$PWD=." CXXFLAGS="-O2 -ffile-prefix-map=$PWD=."

		echo "== C runtime"
		mkdir -p build-crt
		(
			cd build-crt
			"../$MINGW/mingw-w64-crt/configure" \
				--prefix="/usr/$T" \
				--host="$T" \
				--with-sysroot="$stage/usr/$T" \
				--enable-lib64 \
				--disable-lib32 \
				--enable-wildcard
			make -O -j"$(nproc)"
			make DESTDIR="$stage" install
		)

		echo "== winpthreads"
		mkdir -p build-winpthreads
		(
			cd build-winpthreads
			"../$MINGW/mingw-w64-libraries/winpthreads/configure" \
				--prefix="/usr/$T" \
				--host="$T" \
				--enable-shared \
				--enable-static
			make -O -j"$(nproc)"
			make DESTDIR="$stage" install
		)
	]],
		env
	)

	sh.run(
		[[
		stage="$PWD/stage"
		export PATH="$stage/usr/bin:$PATH"

		echo "== GCC"
		mkdir -p build-gcc
		(
			flags="-O2 -ffile-prefix-map=$PWD=."
			export CFLAGS_FOR_TARGET="$flags" CXXFLAGS_FOR_TARGET="$flags" LDFLAGS_FOR_TARGET=
			sysroot="$PWD/sysroot"
			cd build-gcc
			"../$GCC/configure" \
				--prefix=/usr \
				--libdir=/usr/lib \
				--libexecdir=/usr/lib \
				--mandir=/usr/share/man \
				--infodir=/usr/share/info \
				--target="$T" \
				--with-sysroot="/usr/$T" \
				--with-build-sysroot="$sysroot" \
				--with-bugurl=https://gitlab.com/zillowe/zillwen/zusty/zoidberg/-/issues \
				--with-gcc-major-version-only \
				--with-system-zlib \
				--enable-checking=release \
				--enable-fully-dynamic-string \
				--enable-host-bind-now \
				--enable-host-pie \
				--enable-languages=c,c++,lto \
				--enable-libgomp \
				--enable-libstdcxx-filesystem-ts=yes \
				--enable-libstdcxx-time=yes \
				--enable-lto \
				--enable-shared \
				--enable-static \
				--enable-threads=posix \
				--enable-tls \
				--disable-bootstrap \
				--disable-fixincludes \
				--disable-libcc1 \
				--disable-libstdcxx-pch \
				--disable-multilib \
				--disable-nls \
				--disable-sjlj-exceptions \
				--disable-werror
			# `gcc -v` prints these: without the build directory.
			grep -q '^TOPLEVEL_CONFIGURE_ARGUMENTS=' Makefile
			sed -i "/^TOPLEVEL_CONFIGURE_ARGUMENTS=/s|$sysroot|/build/sysroot|g" Makefile
			make -O -j"$(nproc)" LDFLAGS_FOR_TARGET=
			make DESTDIR="$stage" LDFLAGS_FOR_TARGET= install
		)

		cd stage/usr
		ln -s "$T-gcc" "bin/$T-cc"
		# DLLs beside each other, as Arch Linux, for copying next to a program.
		mkdir -p "$T/bin"
		find "$T/lib" "lib/gcc/$T" -name '*.dll' -exec mv -t "$T/bin" {} +
		"$T-strip" --strip-unneeded "$T"/bin/*.dll
		# libgcc is always built with debugging information.
		find "lib/gcc/$T" -name '*.a' -exec "$T-strip" --strip-debug {} +
		# What @core/gcc and @core/binutils have too, and what only GCC's
		# plugins, GDB on Windows and libtool would read.
		rm -rf share/info share/locale share/man/man7 share/gcc-* lib/bfd-plugins
		rm -rf "lib/gcc/$T"/*/install-tools "lib/gcc/$T"/*/plugin
		find "$T" "lib/gcc/$T" \( -name '*.la' -o -name '*-gdb.py' \) -delete
		find . -depth -type d -empty -delete
	]],
		env
	)
end

function package()
	-- Nothing may be outside the target's own names: it would be in the way
	-- of the system's own compiler.
	sh.run(
		[[
		cp -a stage/. "$ROOT/"
		cd "$ROOT"
		stray="$(find usr ! -type d ! -path "usr/bin/$T-*" ! -path "usr/$T/*" ! -path "usr/lib/gcc/$T/*" \
			! -path "usr/share/man/man1/$T-*")"
		if [ -n "$stray" ]; then
			echo "Files that do not belong to the cross toolchain:" >&2
			echo "$stray" >&2
			exit 1
		fi
	]],
		env
	)
	zlicense(env.MINGW .. "/COPYING")
	zlicense(env.MINGW .. "/COPYING.MinGW-w64/COPYING.MinGW-w64.txt")
	zlicense(env.MINGW .. "/COPYING.MinGW-w64-runtime/COPYING.MinGW-w64-runtime.txt")
	zlicense(env.MINGW .. "/mingw-w64-libraries/winpthreads/COPYING", "COPYING.winpthreads")
	zlicense(env.GCC .. "/COPYING3")
	zlicense(env.GCC .. "/COPYING3.LIB")
	zlicense(env.GCC .. "/COPYING.RUNTIME")
end

function test()
	-- The staged toolchain (it finds its files relative to itself) builds
	-- Windows programs. They cannot run here: their headers and imports are
	-- looked at instead.
	sh.run(
		[=[
		export PATH="$ROOT/usr/bin:$PATH"
		unset CFLAGS CXXFLAGS CPPFLAGS LDFLAGS
		w="$(mktemp -d "$PWD/mingw-test.XXXXXX")"
		cd "$w"
		test "$("$T-gcc" -dumpmachine)" = "$T"
		"$T-gcc" -v 2>&1 | grep -q '^Thread model: posix'
		imports() { "$T-objdump" -p "$1" | sed -n 's/^\s*DLL Name: //p'; }
		is_pe() { "$T-objdump" -f "$1" | grep -q 'file format pei-x86-64'; }

		echo "== C, with a resource (windres)"
		cat > hello.c <<'EOF'
#include <windows.h>
#include <stdio.h>
int main(void) { printf("%lu\n", GetCurrentProcessId()); return 0; }
EOF
		printf '1 VERSIONINFO\nFILEVERSION 1,0,0,0\nBEGIN\nEND\n' > hello.rc
		"$T-windres" hello.rc -O coff -o hello-res.o
		"$T-gcc" -O2 -Wall -Werror hello.c hello-res.o -o hello.exe
		is_pe hello.exe
		imports hello.exe | grep -qx 'KERNEL32.dll'
		"$T-objdump" -h hello.exe | grep -q '\.rsrc'

		echo "== C++, all of its runtime static"
		cat > cxx.cpp <<'EOF'
#include <filesystem>
#include <iostream>
#include <stdexcept>
#include <thread>
thread_local int n = 1;
int main() {
	std::thread t([] { ++n; });
	t.join();
	try {
		throw std::runtime_error("zoidberg");
	} catch (const std::exception &e) {
		std::cout << e.what() << std::filesystem::current_path() << n << std::endl;
	}
}
EOF
		"$T-g++" -std=c++20 -O2 -static cxx.cpp -o static.exe
		is_pe static.exe
		imports static.exe
		if imports static.exe | grep -E 'stdc|gcc|pthread'; then
			echo "a static program needs the toolchain's DLLs" >&2
			exit 1
		fi
		"$T-g++" -std=c++20 -O2 cxx.cpp -o shared.exe
		for dll in $(imports shared.exe | grep -E '^lib'); do
			test -f "$ROOT/usr/$T/bin/$dll"
		done
		imports shared.exe | grep -qx 'libstdc++-6.dll'
		"$T-g++" -std=c++20 -O2 -flto -static cxx.cpp -o lto.exe
		is_pe lto.exe

		echo "== A DLL, and an import library (dlltool)"
		echo '__declspec(dllexport) int zoi(void) { return 42; }' > zoi.c
		"$T-gcc" -shared zoi.c -o zoi.dll -Wl,--out-implib,libzoi.dll.a
		printf 'LIBRARY zoi.dll\nEXPORTS\nzoi\n' > zoi.def
		"$T-dlltool" -d zoi.def -l libzoi2.a
		echo 'int zoi(void); int main(void) { return zoi(); }' > use.c
		"$T-gcc" use.c -o use.exe -L. -lzoi2
		imports use.exe | grep -qx 'zoi.dll'

		echo "== As rustc links for x86_64-pc-windows-gnu"
		"$T-gcc" -c -O2 hello.c -o hello.o
		"$T-gcc" -fno-use-linker-plugin -Wl,--dynamicbase -Wl,--disable-auto-image-base -m64 \
			-Wl,--high-entropy-va hello.o -Wl,--as-needed -Wl,-Bstatic -lgcc_eh -l:libpthread.a \
			-Wl,-Bdynamic -ladvapi32 -lbcrypt -lntdll -luserenv -lws2_32 -ldbghelp -lsynchronization \
			-lmingw32 -lmingwex -lmsvcrt -lgcc -luser32 -lkernel32 -lmingw32 -lmingwex -lmsvcrt -lgcc \
			-Wl,--nxcompat -nodefaultlibs -o rust.exe
		is_pe rust.exe

		echo "== Clang (bindgen) finds the headers"
		clang --target=x86_64-pc-windows-gnu -fsyntax-only hello.c

		echo "== What runs on Windows has neither LTO data nor Linux's hardening"
		for lib in libstdc++.a libwinpthread.a libmingwex.a libgomp.a; do
			lib="$ROOT/usr/$T/lib/$lib"
			test -s "$lib"
			"$T-objdump" -h "$lib" > sections
			if grep -q 'gnu\.lto_' sections; then
				echo "$lib has link-time optimisation data" >&2
				exit 1
			fi
			"$T-nm" "$lib" > symbols 2>/dev/null
			if grep -E ' U __(stack_chk_fail|memcpy_chk|sprintf_chk)$' symbols; then
				echo "$lib was built with the build machine's flags" >&2
				exit 1
			fi
		done
		if "$T-gcc" -v 2>&1 | grep -F "$BUILD" || grep -rlF "$BUILD" "$ROOT/usr/$T/lib"; then
			echo "the build directory is recorded there" >&2
			exit 1
		fi
		cd - > /dev/null
		rm -rf "$w"
	]=],
		{ T = env.T, BUILD = BUILD_DIR }
	)
	return true
end
