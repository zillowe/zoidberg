local version = ZOI.VERSION or "1.1.1"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"47b7e1c187c9d1ec52777ba08d636a8178f811816b7d5eae28ef7680e2d4516428445572e655a2b60e8f3af1c6788268cfa16532e4a2ba761f8ba55bb3969870"
-- Release signing key (Netfilter Core Team), matches Arch's validpgpkeys.
local signing_key = "8C5F7146A1757A65E2422A94D70D1A666ACF2B21"

-- As Arch Linux builds it. Upstream's qa programs talk to the kernel's
-- conntrack table, which needs root (Arch runs none); test() uses the
-- object API, which does not.

metadata({
	name = "libnetfilter_conntrack",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Library providing an API to the in-kernel connection tracking state table",
	website = "https://www.netfilter.org/projects/libnetfilter_conntrack/",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Netfilter Project",
		website = "https://www.netfilter.org",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libnetfilter_conntrack.so.3" },
		hints = { dnf = "libnetfilter_conntrack", pacman = "libnetfilter_conntrack" },
	},
	tags = { "c", "library", "netfilter", "networking" },
	sources = {
		{
			url = "https://www.netfilter.org/projects/libnetfilter_conntrack/files/libnetfilter_conntrack-" .. version .. ".tar.xz",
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
					"zoi:@core/libmnl",
					"zoi:@core/libnfnetlink",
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
			"zoi:@core/libmnl",
			"zoi:@core/libnfnetlink",
		},
	},
})

local src = "libnetfilter_conntrack-" .. version

function build()
	autotools.configure(src, { "--disable-static" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	zlicense(src .. "/COPYING")
end

function test()
	-- A conntrack entry built in memory with the staged library and
	-- printed in conntrack's text format.
	sh.run([[
		test -f "$ROOT/usr/lib/pkgconfig/libnetfilter_conntrack.pc"
		w="$(mktemp -d "$PWD/nfct-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdio.h>
#include <string.h>
#include <arpa/inet.h>
#include <netinet/in.h>
#include <libnetfilter_conntrack/libnetfilter_conntrack.h>
int main(void)
{
	struct nf_conntrack *ct = nfct_new();
	if (!ct)
		return 1;
	nfct_set_attr_u8(ct, ATTR_L3PROTO, AF_INET);
	nfct_set_attr_u8(ct, ATTR_L4PROTO, IPPROTO_TCP);
	nfct_set_attr_u32(ct, ATTR_IPV4_SRC, inet_addr("192.0.2.1"));
	nfct_set_attr_u32(ct, ATTR_IPV4_DST, inet_addr("192.0.2.2"));
	nfct_set_attr_u16(ct, ATTR_PORT_SRC, htons(40000));
	nfct_set_attr_u16(ct, ATTR_PORT_DST, htons(22));
	char buf[512];
	nfct_snprintf(buf, sizeof(buf), ct, NFCT_T_UNKNOWN, NFCT_O_DEFAULT, 0);
	puts(buf);
	nfct_destroy(ct);
	return strstr(buf, "src=192.0.2.1") && strstr(buf, "dport=22") ? 0 : 2;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lnetfilter_conntrack
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
