local version = ZOI.VERSION or "0.1.11"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Upstream's release tarball, unsigned. The sha512 matches Fedora's sources,
-- Gentoo's Manifest and Alpine Linux's APKBUILD.
local sha512 =
	"0ab98c2fa4b58cf6fee89c88602725b8b5e8e5a171a6976cdd8cff4dfc1cd3e5b747868da74fccd1bca66b9fa524ceae1c4f1ad5ee653a44ff81df6916ab5328"

-- Strings with a length, for rsyslog and liblognorm. The build system is
-- regenerated, as Fedora does (the tarball's is from 2018).

metadata({
	name = "libestr",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "String handling library used by rsyslog",
	website = "https://libestr.adiscon.com/",
	git = "https://github.com/rsyslog/libestr",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Rainer Gerhards, Adiscon GmbH",
		website = "https://www.rsyslog.com/",
	},
	provides = { "libestr.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		libs = { "libestr.so.0" },
		hints = { dnf = "libestr", apt = "libestr0" },
	},
	tags = { "c", "library", "logging" },
	sources = {
		{
			url = "https://libestr.adiscon.com/files/download/libestr-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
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

local src = "libestr-" .. version

function prepare()
	sh.run([[cd "$SRC" && autoreconf -fi]], { SRC = src })
end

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
	-- Upstream has no tests. A program built against the staged library.
	sh.run([[
		test -e "$ROOT/usr/lib/libestr.so.0"
		cat > estr-test.c <<'C'
#include <libestr.h>
int main(void)
{
	es_str_t *s = es_newStrFromCStr("zoi 42", 6);
	return !(s && es_strlen(s) == 6 && es_strbufcmp(s, (unsigned char *)"zoi 42", 6) == 0);
}
C
		gcc estr-test.c -o estr-test -I"$ROOT/usr/include" -L"$ROOT/usr/lib" -lestr
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./estr-test
	]])
	return true
end
