local version = ZOI.VERSION or "2.10"
local sha512 =
	"a3dae5e4a6b93b1f5bf7435e8ab114a9be57252e9efc5dd444947d7a2d031b0819f34bcaeb35f60b5629a01b1238d738735a64db8f672be9690d3c80094511a4"
-- Upstream publishes no signature; the release tarball, as Arch Linux uses
-- it, is pinned by hash. The hash matches Gentoo's Manifest and Fedora's
-- sources (sha512).

metadata({
	name = "lzo",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Portable lossless data compression library",
	website = "https://www.oberhumer.com/opensource/lzo",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Markus F.X.J. Oberhumer",
		website = "https://www.oberhumer.com",
	},
	provides = { "liblzo2.so", "libminilzo.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "liblzo2.so.2", "libminilzo.so.0" },
		hints = { dnf = "lzo lzo-minilzo", pacman = "lzo" },
	},
	tags = { "c", "library", "compression" },
	sources = {
		{
			url = "https://www.oberhumer.com/opensource/lzo/download/lzo-" .. version .. ".tar.gz",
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	-- As Arch Linux: the shared library, plus a shared build of minilzo.
	cmd(
		[[
		cd "lzo-$VER"
		./configure --prefix=/usr --enable-shared
		make

		gcc ${CPPFLAGS:-} ${CFLAGS:-} -fpic -Iinclude/lzo -o minilzo/minilzo.o -c minilzo/minilzo.c
		gcc ${LDFLAGS:-} -shared -o libminilzo.so.0 -Wl,-soname,libminilzo.so.0 minilzo/minilzo.o

		make test
		make check
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "lzo-$VER"
		make DESTDIR="$ROOT" install

		install -m755 libminilzo.so.0 "$ROOT/usr/lib"
		install -p -m644 minilzo/minilzo.h "$ROOT/usr/include/lzo"
		ln -s libminilzo.so.0 "$ROOT/usr/lib/libminilzo.so"
	]],
		opts
	)

	zlicense("lzo-" .. version .. "/COPYING")
end

function test()
	-- Upstream's checks, as Arch Linux's check() runs them (make test is
	-- the larger one); then a program built against the staged liblzo2
	-- and libminilzo round-trips a buffer through each.
	cmd(
		[[
		make -C "lzo-$VER" test
		make -C "lzo-$VER" check
		test -f "$ROOT/usr/include/lzo/lzo1x.h"
		test -e "$ROOT/usr/lib/liblzo2.so.2"
		test -e "$ROOT/usr/lib/libminilzo.so.0"
		w="$(mktemp -d "$PWD/lzo-test.XXXXXX")"
		cat > "$w/t.c" <<'C'
#include <string.h>
#include LZO_HEADER
static unsigned char src[8192], dst[8192 + 8192 / 16 + 64 + 3], out[8192];
static lzo_align_t wrk[(LZO1X_1_MEM_COMPRESS + sizeof(lzo_align_t) - 1) / sizeof(lzo_align_t)];
int main(void)
{
	lzo_uint n = sizeof(dst), m = sizeof(out);
	if (lzo_init() != LZO_E_OK)
		return 1;
	for (int i = 0; i < 8192; i++)
		src[i] = (unsigned char)"zoidberg"[i % 8];
	if (lzo1x_1_compress(src, sizeof(src), dst, &n, wrk) != LZO_E_OK || n >= sizeof(src))
		return 2;
	if (lzo1x_decompress_safe(dst, n, out, &m, NULL) != LZO_E_OK || m != sizeof(src))
		return 3;
	return memcmp(src, out, sizeof(src)) ? 4 : 0;
}
C
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		gcc -I"$ROOT/usr/include" -DLZO_HEADER='<lzo/lzo1x.h>' "$w/t.c" -o "$w/lzo2" -L"$ROOT/usr/lib" -llzo2
		"$w/lzo2"
		gcc -I"$ROOT/usr/include/lzo" -DLZO_HEADER='<minilzo.h>' "$w/t.c" -o "$w/mini" -L"$ROOT/usr/lib" -lminilzo
		"$w/mini"
		rm -rf "$w"
	]],
		opts
	)
	return true
end
