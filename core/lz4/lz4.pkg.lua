local version = ZOI.VERSION or "1.11.1"
local sha512 = "1b9ecf6b5d0b53be6a7e28f85c63daeecfbf55dee2759dab5eb4647675975ccfe426152e382c30b8a8adb4038d40b312cceac4c56f348fb0977919869aa24669"
-- Upstream publishes the release tarball with a SHA-256 checksum but no
-- signature; the hash below was checked against it.

metadata({
	name = "lz4",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Extremely fast compression algorithm",
	website = "https://lz4.org",
	license = "BSD-2-Clause AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Yann Collet",
		website = "https://github.com/lz4/lz4",
	},
	bins = { "lz4", "lz4c", "lz4cat", "unlz4" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "liblz4.so.1" },
		hints = { dnf = "lz4-libs", pacman = "lz4" },
	},
	tags = { "c", "library", "cli", "compression" },
	sources = {
		{
			url = "https://github.com/lz4/lz4/releases/download/v" .. version .. "/lz4-" .. version .. ".tar.gz",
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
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
	cmd(
		[[
		cd "lz4-$VER"
		meson setup _build build/meson \
			--prefix=/usr \
			--buildtype=plain \
			-Ddefault_library=shared \
			-Dprograms=true
		meson compile -C _build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "lz4-$VER"
		meson install -C _build --destdir "$ROOT"
	]],
		opts
	)

	-- lib/ (BSD-2-Clause) and programs/ (GPL-2.0) carry their own licenses;
	-- suffix the directory so they don't collide.
	local src = "lz4-" .. version
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/lib/LICENSE", "LICENSE.lib")
	zlicense(src .. "/programs/COPYING", "COPYING.programs")
end

function test()
	-- As Arch Linux's check(), a file round-trips through the staged lz4
	-- (here its own binary); the frame passes lz4's integrity test; and a
	-- program built against the staged liblz4 round-trips a buffer.
	cmd(
		[[
		test -e "$ROOT/usr/lib/liblz4.so.1"
		test -f "$ROOT/usr/include/lz4.h"
		test -f "$ROOT/usr/lib/pkgconfig/liblz4.pc"
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		Z="$ROOT/usr/bin/lz4"
		"$Z" --version 2>&1 | grep -qF "v$VER"
		echo hello | "$Z" -c | "$Z" -dc | grep -qx hello
		w="$(mktemp -d "$PWD/lz4-test.XXXXXX")"
		"$Z" -q -9 "$Z" "$w/bin.lz4"
		"$Z" -q -t "$w/bin.lz4"
		"$Z" -q -d "$w/bin.lz4" "$w/bin"
		cmp "$Z" "$w/bin"
		cat > "$w/t.c" <<'C'
#include <string.h>
#include <lz4.h>
int main(void)
{
	char src[4096], dst[LZ4_COMPRESSBOUND(4096)], out[4096];
	for (int i = 0; i < 4096; i++)
		src[i] = "zoidberg"[i % 8];
	int n = LZ4_compress_default(src, dst, sizeof(src), sizeof(dst));
	if (n <= 0 || n >= 4096)
		return 1;
	if (LZ4_decompress_safe(dst, out, n, sizeof(out)) != 4096)
		return 2;
	return memcmp(src, out, sizeof(src)) ? 3 : 0;
}
C
		gcc -I"$ROOT/usr/include" "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -llz4
		"$w/t"
		rm -rf "$w"
	]],
		opts
	)
	return true
end
