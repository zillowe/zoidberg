local version = ZOI.VERSION or "1.0.8"
local sh = REQUIRE("sh")
local sha512 =
	"083f5e675d73f3233c7930ebe20425a533feedeaaa9d8cc86831312a6581cefbe6ed0d08d2fa89be81082f2a5abdabca8b3c080bf97218a1bd59dc118a30b9f3"
-- Release signing key (Mark Wielaard; signed by subkey
-- 12768A96795990107A0D2FDFFC57E3CCACD99A78), matches Arch's validpgpkeys.
local signing_key = "EC3CFE88F6CA0788774F5C1D1AA44BE649DE760A"

-- As Arch Linux builds it: the shared library (soname libbz2.so.1.0, with
-- a libbz2.so.1 link for other distributions' programs), the programs
-- linked to it, Arch's pkg-config file (files/) and upstream's tests. Two
-- of Rocky Linux's patches (patches/): bzip2recover no longer writes past
-- its block tables when a file has too many blocks, and the manual says
-- bzip2 never adds a second .bz2 suffix. As Rocky, the bzdiff, bzgrep and
-- bzmore manuals and their bzcmp, bzegrep, bzfgrep and bzless names. One
-- package, as Arch: Rocky's libs, devel and static split would change
-- what every dependent installs. Rocky's soname patch (libbz2.so.1) is
-- not taken, as programs built against libbz2.so.1.0 would no longer run.

metadata({
	name = "bzip2",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "A high-quality data compression program",
	website = "https://sourceware.org/bzip2/",
	license = "bzip2-1.0.6",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Julian Seward",
		website = "https://sourceware.org/bzip2/",
	},
	bins = {
		"bunzip2",
		"bzcat",
		"bzcmp",
		"bzdiff",
		"bzegrep",
		"bzfgrep",
		"bzgrep",
		"bzip2",
		"bzip2recover",
		"bzless",
		"bzmore",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libbz2.so.1" },
		hints = { dnf = "bzip2-libs", pacman = "bzip2" },
	},
	tags = { "c", "library", "cli", "compression" },
	sources = {
		{
			url = {
				"https://mirrors.kernel.org/sourceware/bzip2/bzip2-" .. version .. ".tar.gz",
				"https://sourceware.org/pub/bzip2/bzip2-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
					-- test() checks the pkg-config file
					"zoi:@core/pkgconf",
					"zoi:@core/sed",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

local src = "bzip2-" .. version

function prepare()
	sh.run(
		[[
		cd "$SRC"
		patch -Np1 -i "$PKGLUADIR/patches/bzip2-6.0-sast.patch"
		patch -Np2 -i "$PKGLUADIR/patches/man_gzipdiff.patch"
		sed "s|@VERSION@|$VER|" "$PKGLUADIR/files/bzip2.pc" > bzip2.pc
	]],
		{ SRC = src, VER = version }
	)
end

function build()
	-- As Arch Linux: the library and bzip2-shared, then bzip2recover (the
	-- Makefile's own flags, -O2 -g among them, with the build's on top).
	sh.run(
		[[
		cd "$SRC"
		make -f Makefile-libbz2_so CC="gcc ${CFLAGS:-} ${CPPFLAGS:-} ${LDFLAGS:-}"
		make bzip2 bzip2recover CC="gcc ${CFLAGS:-} ${CPPFLAGS:-} ${LDFLAGS:-}"
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		cd "$SRC"
		install -dm755 "$ROOT"/usr/bin "$ROOT"/usr/lib/pkgconfig "$ROOT"/usr/include "$ROOT"/usr/share/man/man1

		install -m755 bzip2-shared "$ROOT/usr/bin/bzip2"
		install -m755 bzip2recover bzdiff bzgrep bzmore "$ROOT/usr/bin/"
		ln -sf bzip2 "$ROOT/usr/bin/bunzip2"
		ln -sf bzip2 "$ROOT/usr/bin/bzcat"
		ln -sf bzdiff "$ROOT/usr/bin/bzcmp"
		ln -sf bzgrep "$ROOT/usr/bin/bzegrep"
		ln -sf bzgrep "$ROOT/usr/bin/bzfgrep"
		ln -sf bzmore "$ROOT/usr/bin/bzless"

		cp -a libbz2.so* "$ROOT/usr/lib/"
		ln -sf "libbz2.so.$VER" "$ROOT/usr/lib/libbz2.so"
		ln -sf "libbz2.so.$VER" "$ROOT/usr/lib/libbz2.so.1"

		install -m644 bzlib.h "$ROOT/usr/include/"
		install -m644 bzip2.pc "$ROOT/usr/lib/pkgconfig/"

		cd "$ROOT/usr/share/man/man1"
		install -m644 "$OLDPWD/bzip2.1" "$OLDPWD/bzdiff.1" "$OLDPWD/bzgrep.1" "$OLDPWD/bzmore.1" .
		for m in bunzip2 bzcat bzip2recover; do ln -sf bzip2.1 "$m.1"; done
		ln -sf bzdiff.1 bzcmp.1
		ln -sf bzgrep.1 bzegrep.1
		ln -sf bzgrep.1 bzfgrep.1
		ln -sf bzmore.1 bzless.1
	]],
		{ SRC = src, VER = version }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests, as Arch Linux runs them: the sample files
	-- compressed and decompressed at three block sizes and compared.
	-- Then the staged programs and library: a round trip through bzip2,
	-- bzcat and bzgrep, and a program built against bzlib.h and the
	-- pkg-config file.
	sh.run([[make -C "$SRC" test]], { SRC = src })
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		b="$ROOT/usr/bin"
		w="$(mktemp -d "$PWD/bzip2-test.XXXXXX")"
		cd "$w"
		seq 1 20000 > numbers
		cp numbers numbers.orig
		"$b/bzip2" -9 numbers
		test -f numbers.bz2
		"$b/bzcat" numbers.bz2 | cmp - numbers.orig
		test "$(PATH="$b:$PATH" "$b/bzgrep" -c '^1234$' numbers.bz2)" = 1
		"$b/bunzip2" numbers.bz2
		cmp numbers numbers.orig
		test "$(PKG_CONFIG_SYSROOT_DIR="$ROOT" PKG_CONFIG_LIBDIR="$ROOT/usr/lib/pkgconfig" pkgconf --modversion bzip2)" = "$VER"
		cat > bz.c <<'C'
#include <stdio.h>
#include <string.h>
#include <bzlib.h>
int main(void)
{
	char in[] = "zoi zoi zoi zoi zoi zoi zoi zoi", packed[256], out[256];
	unsigned int packed_len = sizeof(packed), out_len = sizeof(out);
	if (BZ2_bzBuffToBuffCompress(packed, &packed_len, in, sizeof(in), 9, 0, 0) != BZ_OK)
		return 1;
	if (BZ2_bzBuffToBuffDecompress(out, &out_len, packed, packed_len, 0, 0) != BZ_OK)
		return 2;
	puts(BZ2_bzlibVersion());
	return out_len == sizeof(in) && memcmp(in, out, out_len) == 0 ? 0 : 3;
}
C
		gcc -I"$ROOT/usr/include" bz.c -o bz -L"$ROOT/usr/lib" -lbz2
		./bz | grep -F "$VER"
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
