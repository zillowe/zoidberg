local version = ZOI.VERSION or "4.2.2"
local sha512 = "eb9e7f51b5385fb349cc4fba3a45ffdf0dd53be6dfc74932dc01258158a10514667960c530c47dd9dfc5aa18be2bd94859d80499844c5713710581e6ac6259a9"
-- Release signing key (Vincent Lefèvre), as listed on mpfr.org.
local signing_key = "A534BE3F83E241D918280AEB5831D11A0D4DB02A"

metadata({
	name = "mpfr",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "Multiple-precision floating-point library",
	website = "https://www.mpfr.org/",
	license = "LGPL-3.0-or-later AND GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The MPFR developers",
		website = "https://www.mpfr.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libmpfr.so.6" },
		hints = { dnf = "mpfr", pacman = "mpfr" },
	},
	tags = { "c", "library", "math" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/mpfr/mpfr-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/mpfr/mpfr-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/mpfr/mpfr-" .. version .. ".tar.xz",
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
					-- Arch packaging assumes the base-devel group
					"zoi:@core/gcc",
					"zoi:@core/gmp",
					"zoi:@core/make",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/gmp",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	cmd(
		[[
		cd "mpfr-$VER"
		./configure \
			--prefix=/usr \
			--enable-thread-safe \
			--enable-shared
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "mpfr-$VER" DESTDIR="$ROOT" install
		# It names libgmp.la, which gmp no longer ships.
		rm -f "$ROOT/usr/lib/libmpfr.la"
	]],
		opts
	)

	-- The library is LGPL-3.0-or-later; COPYING (GPL-3.0) is the text it
	-- builds on.
	zlicense("mpfr-" .. version .. "/COPYING.LESSER")
	zlicense("mpfr-" .. version .. "/COPYING")
end

function test()
	-- Upstream's test suite and its check that the library exports only
	-- mpfr_ symbols, as Arch Linux's check() runs them; then a program
	-- built against the staged library computes pi to 200 bits.
	cmd(
		[[
		make -C "mpfr-$VER" check
		make -C "mpfr-$VER" check-exported-symbols
		test -e "$ROOT/usr/lib/libmpfr.so"
		w="$(mktemp -d "$PWD/mpfr-test.XXXXXX")"
		cat > "$w/t.c" <<'C'
#include <stdio.h>
#include <string.h>
#include <mpfr.h>
int main(void)
{
	char buf[64];
	mpfr_t pi;
	mpfr_init2(pi, 200);
	mpfr_const_pi(pi, MPFR_RNDN);
	mpfr_snprintf(buf, sizeof(buf), "%.40Rf", pi);
	mpfr_clear(pi);
	puts(buf);
	if (strcmp(buf, "3.1415926535897932384626433832795028841972"))
		return 1;
	return strcmp(mpfr_get_version(), MPFR_VERSION_STRING) ? 2 : 0;
}
C
		gcc -I"$ROOT/usr/include" "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -lmpfr -lgmp
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
		rm -rf "$w"
	]],
		opts
	)
	return true
end
