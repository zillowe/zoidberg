local version = ZOI.VERSION or "0.3.1-rc8"
local sh = REQUIRE("sh")
-- The last release (2002); its site (reiserfs.linux.kiev.ua) is gone, so
-- this is Gentoo's distfile mirror of the original tarball. The hash is
-- Gentoo's Manifest (sha512). No signature was ever published.
local sha512 =
	"65266ab5a598b2073e6893da6554bdfe43796be3bd608eb7c4f687c3ef6ed395ce67def49b62d2b3705dfdeb38bd5f5d1c91fec6ad7323788d490058b015c26d"
-- Gentoo's patches: an autoconf macro quoting fix and the C99 fixes of
-- configure's own test programs.
local patches = {
	"progsreiserfs-0.3.1_rc8-autotools.patch",
	"progsreiserfs-0.3.1_rc8-c99-configure.patch",
}

-- libreiserfs and libdal, the user-space ReiserFS (3.x) libraries
-- partclone (its reiserfs cloning) and TestDisk (reiserfs recognition)
-- link. Arch Linux does not package it (its partclone and testdisk build
-- without reiserfs); built as Gentoo builds it: the libraries only (the
-- old resize and copy tools have destroyed data and are not installed),
-- without NLS (the bundled libintl), -Werror off. C17 (-std=gnu17), for
-- the 2002 code under GCC 15. No test suite: test() builds a program
-- against the staged libraries.

local sources = {
	{
		url = "https://distfiles.gentoo.org/distfiles/c1/progsreiserfs-" .. version .. ".tar.gz",
		sha512 = sha512,
	},
}
for _, p in ipairs(patches) do
	table.insert(sources, { path = "patches/" .. p })
end

metadata({
	name = "progsreiserfs",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Library for accessing and manipulating ReiserFS partitions",
	website = "https://packages.gentoo.org/packages/sys-fs/progsreiserfs",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Yury Umanets",
		website = "https://packages.gentoo.org/packages/sys-fs/progsreiserfs",
	},
	provides = { "libdal.so", "libreiserfs.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { pacman = "progsreiserfs" },
	},
	tags = { "c", "library", "filesystem", "reiserfs" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/util-linux:libs",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/util-linux:libs",
		},
	},
})

local src = "progsreiserfs-" .. version

function prepare()
	for _, p in ipairs(patches) do
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$P"]], { SRC = src, P = p })
	end
end

function build()
	sh.run(
		[[
		# Its own flags turn -Wformat off, which -Wformat-security needs.
		export CFLAGS="${CFLAGS:-} -std=gnu17 -Wno-format-security -Wno-error=format-security"
		cd "$SRC"
		# Its default for the manual pages is /usr/man, which package() missed.
		./configure --prefix=/usr --libdir=/usr/lib --mandir=/usr/share/man --disable-static --disable-nls \
			--disable-Werror --disable-debug
		make
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		# libreiserfs is linked again here, against the libdal just staged.
		LIBRARY_PATH="$ROOT/usr/lib" make -C "$SRC" DESTDIR="$ROOT" install
		find "$ROOT" -name '*.la' -delete
		# As Gentoo: the libraries only, without the tools' manual pages.
		rm -rf "$ROOT/usr/sbin" "$ROOT/usr/bin" "$ROOT/usr/share/man"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- The staged libraries export the file system and device layers, and a
	-- program including the staged headers links against them.
	sh.run([[
		# With a /usr/man, mandb looks there first and can fail on it.
		test ! -e "$ROOT/usr/man"
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		rfs="$(ls "$ROOT"/usr/lib/libreiserfs*.so.* | head -n1)"
		dal="$(ls "$ROOT"/usr/lib/libdal*.so.* | head -n1)"
		nm -D "$rfs" | grep -q ' T reiserfs_fs_open'
		nm -D "$dal" | grep -q ' T dal_'
		w="$(mktemp -d "$PWD/reiserfs-test.XXXXXX")"
		cat > "$w/t.c" <<'C'
#include <reiserfs/reiserfs.h>
int main(void)
{
	return (void *)reiserfs_fs_open == (void *)0;
}
C
		gcc -I"$ROOT/usr/include" "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -lreiserfs -ldal
		"$w/t"
		rm -rf "$w"
	]])
	return true
end
