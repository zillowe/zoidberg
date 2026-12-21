local version = ZOI.VERSION or "1.0.5"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"16fa48e74c9da7724a85c655dfb0abd8369392627934639d65de951543e1447ac3e048d231248f1ce8861443c2ef62654a85a81feeedbbffaf2e5744f6cf4c9f"
-- Release signing key (Netfilter Core Team), from upstream's published keys.
-- It expired after 1.0.5 was signed; the signature still verifies (zoi
-- package doctor warns that the key is not valid today).
local signing_key = "37D964ACC04981C75500FB9BD55D978A8A1420E4"

-- As Arch Linux builds it. Upstream has no tests (Arch runs none); test()
-- builds and parses a netlink message with the staged library.

metadata({
	name = "libmnl",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Minimalistic user-space library oriented to Netlink developers",
	website = "https://www.netfilter.org/projects/libmnl/",
	license = "LGPL-2.1-or-later",
	sources = {
		{
			url = "https://www.netfilter.org/projects/libmnl/files/libmnl-" .. version .. ".tar.bz2",
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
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
		libs = { "libmnl.so.0" },
		hints = { dnf = "libmnl", pacman = "libmnl" },
	},
	tags = { "c", "library", "netlink", "networking" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/make",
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

local src = "libmnl-" .. version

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
	-- No socket: a netlink message with a string attribute is built in a
	-- buffer, then validated and parsed back.
	sh.run([[
		test -f "$ROOT/usr/lib/pkgconfig/libmnl.pc"
		w="$(mktemp -d "$PWD/libmnl-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <string.h>
#include <libmnl/libmnl.h>
static int cb(const struct nlattr *a, void *data)
{
	if (mnl_attr_get_type(a) == 1 && mnl_attr_validate(a, MNL_TYPE_NUL_STRING) == 0)
		*(const char **)data = mnl_attr_get_str(a);
	return MNL_CB_OK;
}
int main(void)
{
	char buf[MNL_SOCKET_BUFFER_SIZE];
	struct nlmsghdr *n = mnl_nlmsg_put_header(buf);
	n->nlmsg_type = 16;
	mnl_attr_put_strz(n, 1, "zoi");
	if (!mnl_nlmsg_ok(n, n->nlmsg_len))
		return 1;
	const char *got = NULL;
	mnl_attr_parse(n, 0, cb, &got);
	return got && strcmp(got, "zoi") == 0 ? 0 : 2;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lmnl
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
