local version = ZOI.VERSION or "1.71.0"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"3e8702d86ce7fd85e578bf04fcf1283a090d369e9d6530144212726c07c70a5efc53afde16bac877ffc7e8ea7eabc65868e9156e67ce7c424ab5849f4f79cac0"
-- Upstream signs releases (key F4F3B91474D1EB29889BD0EF7E8403D5D673C366, Tatsuhiro Tsujikawa),
-- but the key is only bound with SHA-1 self-signatures, which Zoi's
-- verifier rejects. The signature was checked with gpg when this hash was
-- recorded; the pinned hash is the trust anchor.

-- As Arch Linux builds it: the library only, with upstream's tests (the
-- release tarball bundles munit, which Arch fetches as a submodule).

metadata({
	name = "libnghttp2",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Framing layer of the HTTP/2 protocol, implemented as a C library",
	website = "https://nghttp2.org",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Tatsuhiro Tsujikawa",
		website = "https://nghttp2.org",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libnghttp2.so.14" },
		hints = { dnf = "libnghttp2", pacman = "libnghttp2" },
	},
	tags = { "c", "library", "http", "networking" },
	sources = {
		{
			url = "https://github.com/nghttp2/nghttp2/releases/download/v" .. version .. "/nghttp2-" .. version .. ".tar.xz",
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

local src = "nghttp2-" .. version

function build()
	-- Arch Linux's options.
	autotools.configure(src, {
		"--disable-static",
		"--disable-examples",
		"--disable-python-bindings",
		"--enable-lib-only",
	})
	autotools.make(src)
end

function package()
	autotools.install(src .. "/lib")
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (framing, HPACK and session state machines), as
	-- Arch Linux runs them; then a program built against the staged
	-- library compresses headers with HPACK and inflates them back.
	autotools.check(src)
	sh.run(
		[[
		w="$(mktemp -d "$PWD/nghttp2-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdio.h>
#include <string.h>
#include <nghttp2/nghttp2.h>
#define NV(n, v) { (uint8_t *)n, (uint8_t *)v, sizeof(n) - 1, sizeof(v) - 1, NGHTTP2_NV_FLAG_NONE }
int main(void)
{
	if (strcmp(nghttp2_version(0)->version_str, VER))
		return 1;
	nghttp2_nv nva[] = { NV(":method", "GET"), NV("user-agent", "zoi") };
	nghttp2_hd_deflater *d;
	nghttp2_hd_inflater *in;
	nghttp2_hd_deflate_new(&d, 4096);
	nghttp2_hd_inflate_new(&in);
	uint8_t buf[256];
	ssize_t len = nghttp2_hd_deflate_hd(d, buf, sizeof(buf), nva, 2);
	if (len <= 0)
		return 2;
	int found = 0;
	uint8_t *p = buf;
	for (;;) {
		nghttp2_nv nv;
		int flags;
		ssize_t r = nghttp2_hd_inflate_hd2(in, &nv, &flags, p, (size_t)len, 1);
		if (r < 0)
			return 3;
		p += r;
		len -= r;
		if ((flags & NGHTTP2_HD_INFLATE_EMIT) && nv.valuelen == 3 && !memcmp(nv.value, "zoi", 3))
			found = 1;
		if (flags & NGHTTP2_HD_INFLATE_FINAL)
			break;
	}
	nghttp2_hd_deflate_del(d);
	nghttp2_hd_inflate_del(in);
	return found ? 0 : 4;
}
C
		gcc -DVER="\"$VER\"" -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lnghttp2
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
