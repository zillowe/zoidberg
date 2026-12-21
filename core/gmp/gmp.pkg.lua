local version = ZOI.VERSION or "6.3.0"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"e85a0dab5195889948a3462189f0e0598d331d3457612e2d3350799dba2e244316d256f8161df5219538eb003e4b5343f989aaa00f96321559063ed8c8f29fd2"
-- Release signing key (Niels Möller), as listed on gmplib.org.
local signing_key = "343C2FF0FBEE5EC2EDBEF399F3599FF828C67298"

-- As Arch Linux builds it: the C++ interface, code for every x86-64 CPU
-- chosen at run time (--enable-fat), shadow stack marking, and upstream's
-- tests. Rocky Linux ships 6.2.1; its patches are for that release, IBM Z
-- and its own debuginfo layout.

metadata({
	name = "gmp",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "A free library for arbitrary precision arithmetic",
	website = "https://gmplib.org/",
	license = "GPL-2.0-or-later OR LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GMP developers",
		website = "https://gmplib.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libgmp.so.10", "libgmpxx.so.4" },
		hints = { dnf = "gmp gmp-c++", pacman = "gmp" },
	},
	tags = { "c", "library", "math" },
	sources = {
		{
			-- gmplib.org is not always reachable from CI; fall back to GNU mirrors.
			url = {
				"https://gmplib.org/download/gmp/gmp-" .. version .. ".tar.xz",
				"https://ftpmirror.gnu.org/gnu/gmp/gmp-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/gmp/gmp-" .. version .. ".tar.xz",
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
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/m4",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
		},
	},
})

local src = "gmp-" .. version

function prepare()
	-- The GCC 15 fix (upstream changeset 8e7bb4ae7a18, Arch Linux's patch)
	-- changes acinclude.m4, so configure is regenerated.
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/gmp-gcc-15.patch"
			autoreconf -vif
		]],
			{ SRC = src }
		)
	end)
end

function build()
	-- Marks the library as shadow-stack compatible, as Arch Linux (the
	-- assembly objects carry no CET notes of their own).
	sh.run(
		[[
		cd "$SRC"
		LDFLAGS="${LDFLAGS:-} -Wl,-z,shstk" ./configure \
			--build=x86_64-pc-linux-gnu \
			--prefix=/usr \
			--enable-cxx \
			--enable-fat
	]],
		{ SRC = src }
	)
	autotools.as_needed(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[
		rm -f "$ROOT/usr/share/info/dir"
		find "$ROOT/usr/lib" -name '*.la' -delete
	]])
	-- Dual-licensed: LGPL-3.0-or-later or GPL-2.0-or-later. COPYING is the
	-- GPL-3 text the LGPL-3 builds on.
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LESSERv3")
	zlicense(src .. "/COPYINGv2")
	zlicense(src .. "/COPYINGv3")
end

function test()
	-- Upstream's tests, as Arch Linux runs them; then C and C++ programs
	-- built against the staged library compute 2^200 and 30!.
	autotools.check(src)
	sh.run([[
		w="$(mktemp -d "$PWD/gmp-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdio.h>
#include <gmp.h>
int main(void)
{
	mpz_t x;
	mpz_init(x);
	mpz_ui_pow_ui(x, 2, 200);
	gmp_printf("%Zd\n", x);
	mpz_clear(x);
	return 0;
}
C
		cat > t.cc <<'CC'
#include <iostream>
#include <gmpxx.h>
int main()
{
	mpz_class f = 1;
	for (int i = 2; i <= 30; i++)
		f *= i;
	std::cout << f << std::endl;
}
CC
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lgmp
		g++ -I"$ROOT/usr/include" t.cc -o tcc -L"$ROOT/usr/lib" -lgmpxx -lgmp
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		test "$(./t)" = 1606938044258990275541962092341162602522202993782792835301376
		test "$(./tcc)" = 265252859812191058636308480000000
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
