local version = ZOI.VERSION or "2.0.1"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"0ffdf15b4380fc89bf11f4f64b74ed999099c0ab3ee39cafd52f933a5000f9b1ed3987c8c13533a7cd92474aadd4cc9909a2e1eabc9143f0cb11746385e5fc57"
-- Upstream does not sign releases; the hash below matches the one Gentoo
-- records for the same release asset (net-libs/libnsl Manifest).

-- As Arch Linux builds it (from the tag archive there, hence its
-- autoreconf; the release asset ships its configure). Upstream has no
-- tests (Arch runs none); test() uses the staged library without an NIS
-- server.

metadata({
	name = "libnsl",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Public client interface library for NIS(YP)",
	website = "https://github.com/thkukuk/libnsl",
	license = "LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Thorsten Kukuk",
		website = "https://github.com/thkukuk/libnsl",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libnsl.so.3" },
		hints = { dnf = "libnsl2", pacman = "libnsl" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "nis", "networking" },
	sources = {
		{
			url = "https://github.com/thkukuk/libnsl/releases/download/v" .. version .. "/libnsl-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/libtirpc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libtirpc",
		},
	},
})

local src = "libnsl-" .. version

function build()
	autotools.configure(src, { "--disable-static" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	zlicense(src .. "/COPYING")
	zdoc(src .. "/AUTHORS")
	zdoc(src .. "/NEWS")
	zdoc(src .. "/README")
end

function test()
	-- The NIS client API without a server: error texts and the mapping of
	-- protocol errors.
	sh.run([[
		test -f "$ROOT/usr/lib/pkgconfig/libnsl.pc"
		w="$(mktemp -d "$PWD/libnsl-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdio.h>
#include <string.h>
#include <rpcsvc/ypclnt.h>
#include <rpcsvc/yp_prot.h>
int main(void)
{
	/* A lookup would try to reach ypbind and wait for its timeout. */
	if (!strstr(yperr_string(YPERR_DOMAIN), "domain"))
		return 1;
	return ypprot_err(YP_NOKEY) == YPERR_KEY ? 0 : 2;
}
C
		gcc -I"$ROOT/usr/include" $(pkg-config --cflags libtirpc) t.c -o t -L"$ROOT/usr/lib" -lnsl
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
