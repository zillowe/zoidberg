local version = ZOI.VERSION or "1.4.1"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"cdfbe64e80e30df64dbd536e8104a6bb10471582415d5b45a1dd30eb2a312781b38389a9531243413c14e0f88866a35159b20e77900718f28c1030253a1305b9"
-- Release signing key (Andreas Enge), as listed on multiprecision.org.
local signing_key = "AD17A21EF8AED8F1CC02DBD9F7D5C9BF765C61E3"

-- As Arch Linux builds it, with upstream's tests.

metadata({
	name = "libmpc",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "Library for the arithmetic of complex numbers with arbitrarily high precision",
	website = "https://www.multiprecision.org/",
	license = "LGPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The MPC developers",
		website = "https://www.multiprecision.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libmpc.so.3" },
		hints = { dnf = "libmpc", pacman = "libmpc" },
	},
	tags = { "c", "library", "math" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/mpc/mpc-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/mpc/mpc-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/mpc/mpc-" .. version .. ".tar.xz",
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
					"zoi:@core/gmp",
					"zoi:@core/make",
					"zoi:@core/mpfr",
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
			"zoi:@core/mpfr",
		},
	},
})

local src = "mpc-" .. version

function build()
	autotools.configure(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	-- As Arch Linux: the Info manual named after the package (mpc.info
	-- would clash with the music player client's).
	sh.run([[
		mv "$ROOT/usr/share/info/mpc.info" "$ROOT/usr/share/info/libmpc.info"
		rm -f "$ROOT/usr/share/info/dir"
		find "$ROOT/usr/lib" -name '*.la' -delete
	]])
	zlicense(src .. "/COPYING.LESSER")
end

function test()
	-- Upstream's tests, as Arch Linux runs them; then a program built
	-- against the staged library checks that i * i = -1.
	autotools.check(src)
	sh.run([[
		w="$(mktemp -d "$PWD/libmpc-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <mpc.h>
int main(void)
{
	mpc_t z;
	mpc_init2(z, 128);
	mpc_set_si_si(z, 0, 1, MPC_RNDNN);
	mpc_sqr(z, z, MPC_RNDNN);
	int ok = mpc_cmp_si_si(z, -1, 0) == 0;
	mpc_clear(z);
	return ok ? 0 : 1;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lmpc -lmpfr -lgmp
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
