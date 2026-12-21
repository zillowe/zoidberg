local version = ZOI.VERSION or "1.0.2"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"a5e9ae22831f1d17703f83953f3b0ef898e8b3fa7f0f771b038db51816ddae3158574380ac4d45c09fb8fbb8677e2ccdcc5c4736e3b09de06eac99f899130854"
-- Release signing key (Netfilter Core Team, the older key that signed 1.0.2;
-- it expired in 2024 but the signature predates that), matches Arch's
-- validpgpkeys and core/libmnl. zoi package doctor warns that the key is
-- not valid today; the build checks the signature.
local signing_key = "37D964ACC04981C75500FB9BD55D978A8A1420E4"

-- As Arch Linux builds it. Upstream has no tests (Arch runs none); test()
-- builds a netlink message with the staged library.

metadata({
	name = "libnfnetlink",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Low-level library for netfilter related kernel/userspace communication",
	website = "https://www.netfilter.org/projects/libnfnetlink/",
	license = "GPL-2.0-only",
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
		libs = { "libnfnetlink.so.0" },
		hints = { dnf = "libnfnetlink", pacman = "libnfnetlink" },
	},
	tags = { "c", "library", "netfilter", "networking" },
	sources = {
		{
			url = "https://www.netfilter.org/projects/libnfnetlink/files/libnfnetlink-" .. version .. ".tar.bz2",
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
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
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

local src = "libnfnetlink-" .. version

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
	-- No socket: attributes are added to a netlink message in a buffer and
	-- parsed back with the staged library.
	sh.run([[
		test -f "$ROOT/usr/lib/pkgconfig/libnfnetlink.pc"
		w="$(mktemp -d "$PWD/nfnl-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <string.h>
#include <arpa/inet.h>
#include <libnfnetlink/libnfnetlink.h>
int main(void)
{
	char buf[256] = { 0 };
	struct nlmsghdr *n = (struct nlmsghdr *)buf;
	n->nlmsg_len = NLMSG_LENGTH(sizeof(struct nfgenmsg));
	if (nfnl_addattr32(n, sizeof(buf), 1, htonl(42)) < 0)
		return 1;
	struct nfattr *tb[2] = { 0 };
	nfnl_parse_attr(tb, 1, NFM_NFA(NLMSG_DATA(n)), n->nlmsg_len - NLMSG_SPACE(sizeof(struct nfgenmsg)));
	if (!tb[0])
		return 2;
	return ntohl(*(unsigned int *)NFA_DATA(tb[0])) == 42 ? 0 : 3;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lnfnetlink
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
