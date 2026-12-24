local version = ZOI.VERSION or "1.0.7"
local sh = REQUIRE("sh")
-- Debian's copy of the release tarball (upstream's SourceForge files carry
-- no checksums or signatures); the hash is Debian's libaal_1.0.7-1.dsc
-- (sha256).
local sha256 = "7c8568869d8f54268d690455278cdf5bc9ae9228aa33706017c570bbdaab9891"
-- Debian's patches: 64-bit bit offsets (Debian bug #632632), the CFLAGS
-- configure used to drop, and no redefinitions of the C library's types.
local patches = {
	"bitops.c.diff",
	"enable-additional-flags.patch",
	"no-nonsense.diff",
}

-- The application abstraction library reiser4progs is built on (its
-- device, memory, list and bitmap layers). Arch Linux does not package it;
-- built as Debian builds libaal-dev: static libraries only (libaal and
-- the minimal libaal-minimal), position independent, so reiser4progs and
-- partclone link it in. It is a build dependency only. No test suite:
-- test() builds a program against the staged library.

local sources = {
	{
		url = "https://deb.debian.org/debian/pool/main/liba/libaal/libaal_" .. version .. ".orig.tar.gz",
		name = "libaal-" .. version .. ".tar.gz",
		sha256 = sha256,
	},
}
for _, p in ipairs(patches) do
	table.insert(sources, { path = "patches/" .. p })
end

metadata({
	name = "libaal",
	repo = "core",
	version = version,
	revision = "1",
	description = "Application abstraction library for reiser4progs",
	website = "https://reiser4.wiki.kernel.org/",
	git = "https://github.com/edward6/libaal",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Yury Umanets, Edward Shishkin and the Namesys contributors",
		website = "https://reiser4.wiki.kernel.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { apt = "libaal-dev" },
	},
	tags = { "c", "library", "filesystem", "reiser4", "devel" },
	sources = sources,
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
					"zoi:@core/patch",
				},
			},
		},
	},
})

local src = "libaal-" .. version

function prepare()
	for _, p in ipairs(patches) do
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$P"]], { SRC = src, P = p })
	end
	-- As Debian (dh --with autoreconf).
	sh.run([[cd "$SRC" && autoreconf -fi]], { SRC = src })
end

function build()
	sh.run(
		[[
		export CFLAGS="${CFLAGS:-} -fPIC"
		cd "$SRC"
		./configure --prefix=/usr --libdir=/usr/lib --enable-libminimal --disable-shared
		# configure takes an empty value from getconf on 64-bit systems.
		find . -name Makefile -exec sed -Ei 's/-D_FILE_OFFSET_BITS=( |$)/-D_FILE_OFFSET_BITS=64\1/' {} +
		make
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		make -C "$SRC" DESTDIR="$ROOT" install
		find "$ROOT" -name '*.la' -delete
		install -Dm644 "$SRC"/CREDITS "$SRC"/THANKS -t "$ROOT/usr/share/doc/libaal/"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- A program built against the staged static library sets and finds
	-- bits in a bitmap.
	sh.run([[
		test -f "$ROOT/usr/lib/libaal.a"
		test -f "$ROOT/usr/lib/libaal-minimal.a"
		w="$(mktemp -d "$PWD/libaal-test.XXXXXX")"
		cat > "$w/t.c" <<'C'
#include <aal/libaal.h>
int main(void)
{
	unsigned char map[16] = { 0 };
	aal_set_bits(map, 0, 10);
	return aal_find_next_zero_bit(map, 128, 0) == 10 ? 0 : 1;
}
C
		gcc -I"$ROOT/usr/include" "$w/t.c" -o "$w/t" "$ROOT/usr/lib/libaal.a"
		"$w/t"
		rm -rf "$w"
	]])
	return true
end
