local version = ZOI.VERSION or "1.2.2"
local sh = REQUIRE("sh")
-- Debian's copy of the release tarball (upstream's SourceForge files carry
-- no checksums or signatures); the hash is Debian's
-- reiser4progs_1.2.2-1.dsc (sha256).
local sha256 = "1ddf462f88c50e869c5b2a08d9769c9929b8ec5eef47bb7427f8988a07a5bdbe"
-- Debian's patches: no ldconfig run at install, the profile code without
-- the tools' private helpers, and libedit instead of GNU Readline (whose
-- GPL-3 does not combine with reiser4progs' GPL-2).
local patches = {
	"fix_ldconfig.patch",
	"05_libreiser4~profile.c.patch",
	"Build-with-libedit-instead-of-readline.patch",
	"format-security.patch",
}

-- The Reiser4 file system utilities (mkfs.reiser4, fsck.reiser4,
-- debugfs.reiser4, measurefs.reiser4) and libreiser4, which partclone
-- links for Reiser4 cloning. Arch Linux does not package it; built as
-- Debian builds it: static libraries (libreiser4, libreiser4-minimal,
-- librepair) on @core/libaal, the programs with libedit line editing. No
-- test suite: test() makes a Reiser4 file system in an image file.

local sources = {
	{
		url = "https://deb.debian.org/debian/pool/main/r/reiser4progs/reiser4progs_" .. version .. ".orig.tar.gz",
		name = "reiser4progs-" .. version .. ".tar.gz",
		sha256 = sha256,
	},
}
for _, p in ipairs(patches) do
	table.insert(sources, { path = "patches/" .. p })
end

metadata({
	name = "reiser4progs",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Reiser4 file system utilities and library",
	website = "https://reiser4.wiki.kernel.org/",
	git = "https://github.com/edward6/reiser4progs",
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
	bins = { "debugfs.reiser4", "fsck.reiser4", "measurefs.reiser4", "mkfs.reiser4" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "mkfs.reiser4" },
		hints = { apt = "reiser4progs" },
	},
	tags = { "c", "filesystem", "reiser4", "system" },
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
					"zoi:@core/libaal",
					"zoi:@core/libedit",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/patch",
					"zoi:@core/util-linux:libs",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libedit",
			"zoi:@core/ncurses",
			"zoi:@core/util-linux:libs",
		},
	},
})

local src = "reiser4progs-" .. version

function prepare()
	for _, p in ipairs(patches) do
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$P"]], { SRC = src, P = p })
	end
	-- libedit has no editline/history.h: readline.h declares its functions.
	sh.run(
		[[
		cd "$SRC"
		sed -i '/#include <editline\/history.h>/d' libmisc/ui.c
		sed -i 's| editline/history.h||' configure.ac
		autoreconf -fi
	]],
		{ SRC = src }
	)
end

function build()
	sh.run(
		[[
		# Its plugin interface declares functions without their parameters,
		# which C23 (GCC's default since 15) takes for no parameters.
		export CFLAGS="${CFLAGS:-} -std=gnu17"
		cd "$SRC"
		./configure --prefix=/usr --libdir=/usr/lib --sbindir=/usr/bin \
			--disable-shared --enable-minimal --with-readline
		# As libaal: configure takes an empty value on 64-bit systems.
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
		install -Dm644 "$SRC"/README "$SRC"/NEWS -t "$ROOT/usr/share/doc/reiser4progs/"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- mkfs.reiser4 makes a file system in an image file (the master super
	-- block's magic, "ReIsEr4", is at 64 KiB), and a program built against
	-- the staged static library reports its version.
	sh.run(
		[[
		for b in debugfs.reiser4 fsck.reiser4 measurefs.reiser4 mkfs.reiser4; do
			test -x "$ROOT/usr/bin/$b"
		done
		w="$(mktemp -d "$PWD/reiser4-test.XXXXXX")"
		truncate -s 64M "$w/img"
		"$ROOT/usr/bin/mkfs.reiser4" -y -f "$w/img"
		dd if="$w/img" bs=1 skip=65536 count=7 2>/dev/null | grep -q 'ReIsEr4'
		cat > "$w/t.c" <<'C'
#include <stdio.h>
#include <string.h>
#include <reiser4/libreiser4.h>
int main(int argc, char **argv)
{
	return strcmp(libreiser4_version(), argv[1]) == 0 ? 0 : 1;
}
C
		gcc -I"$ROOT/usr/include" "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -lreiser4 -laal -luuid
		"$w/t" "$VER"
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
