local version = ZOI.VERSION or "1.3.8"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"390c06b8beeb2b0110ab68953d23fef10c823f598146c7fcebce0cb461d6112d0163eded09fd0b5d3e82d0e189a48184ab3d09b994a41f5cbe4799c16eb1a117"
-- Upstream publishes release tarballs without signatures; the hash below
-- matches the one Arch Linux pins for the same tarball.

-- As Arch Linux builds it, with GSSAPI (RPCSEC_GSS) through krb5. Upstream
-- has no tests (Arch runs none); test() uses the staged library's XDR
-- encoding and its network configuration, which need no RPC service.

metadata({
	name = "libtirpc",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Transport-independent RPC library",
	website = "https://sourceforge.net/projects/libtirpc/",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "libtirpc contributors",
		website = "https://sourceforge.net/projects/libtirpc/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libtirpc.so.3" },
		hints = { dnf = "libtirpc", pacman = "libtirpc" },
	},
	backup = {
		"${usrroot}/etc/netconfig",
	},
	tags = { "c", "library", "rpc", "networking" },
	sources = {
		{
			-- SourceForge answers CI's runners with a different file on every
			-- try (its mirrors and master server alike); Gentoo's distfiles
			-- mirror keeps upstream's tarball as released
			-- (88/: the first two hex digits of BLAKE2b("libtirpc-<version>.tar.bz2");
			-- recompute it for a new version)
			url = {
				"https://distfiles.gentoo.org/distfiles/88/libtirpc-" .. version .. ".tar.bz2",
				"https://downloads.sourceforge.net/project/libtirpc/libtirpc/" .. version .. "/libtirpc-" .. version .. ".tar.bz2",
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
					"zoi:@core/gcc",
					"zoi:@core/krb5",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/krb5",
		},
	},
})

local src = "libtirpc-" .. version

function build()
	autotools.configure(src, { "--sysconfdir=/etc", "--disable-static", "--enable-gssapi" })
	autotools.as_needed(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	zlicense(src .. "/COPYING")
end

function test()
	sh.run([[
		grep -q '^udp ' "$ROOT/etc/netconfig"
		readelf -d "$ROOT/usr/lib/libtirpc.so.3" | grep -q 'libgssapi_krb5'
		w="$(mktemp -d "$PWD/libtirpc-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <string.h>
#include <rpc/rpc.h>
int main(void)
{
	char buf[64];
	XDR x;
	int n = 42;
	char *s = "zoi";
	xdrmem_create(&x, buf, sizeof(buf), XDR_ENCODE);
	if (!xdr_int(&x, &n) || !xdr_string(&x, &s, 16))
		return 1;
	int m = 0;
	char out[16] = { 0 }, *o = out;
	xdrmem_create(&x, buf, sizeof(buf), XDR_DECODE);
	if (!xdr_int(&x, &m) || !xdr_string(&x, &o, sizeof(out)))
		return 2;
	return m == 42 && strcmp(out, "zoi") == 0 ? 0 : 3;
}
C
		gcc -I"$ROOT/usr/include/tirpc" t.c -o t -L"$ROOT/usr/lib" -ltirpc
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
