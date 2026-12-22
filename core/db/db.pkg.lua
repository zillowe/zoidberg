local version = ZOI.VERSION or "6.2.32"
local sh = REQUIRE("sh")
local sha512 =
	"83bdbf18a7b9782409cf4563f8d5f11322d5e564a39946c890604a60440a6ea6361e0236bbc30bd4e8e1de1fa9196b8e815fd126baa035f55c5826c2c6aa3401"
-- Oracle publishes no signature for Berkeley DB releases. The tarball is
-- pinned by hash; the hash matches pkgsrc's distinfo (sha512).

-- As Arch Linux builds it: the C, C++ and STL APIs with the dbm and 1.85
-- compatibility interfaces, and Arch's (Gentoo's) configure fix. No test
-- suite runs (it is Tcl-driven and needs --enable-test; Arch runs none);
-- test() exercises the staged tools on a database. Rocky Linux ships only
-- db 5.3 (core/db5.3).

metadata({
	name = "db",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "The Berkeley DB embedded database system",
	website = "https://www.oracle.com/database/technologies/related/berkeleydb.html",
	license = "AGPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Oracle",
		website = "https://www.oracle.com",
	},
	bins = {
		"db_archive",
		"db_checkpoint",
		"db_convert",
		"db_deadlock",
		"db_dump",
		"db_hotbackup",
		"db_load",
		"db_log_verify",
		"db_printlog",
		"db_recover",
		"db_replicate",
		"db_stat",
		"db_tuner",
		"db_upgrade",
		"db_verify",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "db_dump" },
		hints = { dnf = "libdb-utils", pacman = "db" },
	},
	tags = { "c", "library", "database" },
	sources = {
		{
			url = "https://download.oracle.com/berkeley-db/db-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local src = "db-" .. version

function prepare()
	-- Arch Linux's patch (from Gentoo, bugs 898074 and 918936) fixes the
	-- thread-local storage check for compilers that reject passing a
	-- pointer as pthread_key_t; configure is regenerated with upstream's
	-- script, since it changes the autoconf macros.
	sh.run(
		[[
		cd "$SRC"
		patch -Np1 -i "$PKGLUADIR/patches/db-4.8.30-tls-configure.patch"
		cd dist
		./s_config
	]],
		{ SRC = src }
	)
end

function build()
	-- Arch Linux's options, built in upstream's build_unix directory, as
	-- gnu99 (the code predates C23).
	sh.run(
		[[
		cd "$SRC/build_unix"
		export CFLAGS="${CFLAGS:-} -std=gnu99"
		../dist/configure \
			--prefix=/usr \
			--enable-compat185 \
			--enable-shared \
			--enable-static \
			--enable-cxx \
			--enable-dbm \
			--enable-stl
		make -j"$(nproc)" LIBSO_LIBS=-lpthread
	]],
		{ SRC = src }
	)
end

function package()
	-- As Arch Linux, without the HTML documentation, and without libtool
	-- archives and static libraries (makepkg's !libtool and !staticlibs).
	sh.run(
		[[
		make -C "$SRC/build_unix" DESTDIR="$ROOT" install
		rm -r "$ROOT/usr/docs"
		find "$ROOT/usr/lib" \( -name '*.la' -o -name '*.a' \) -delete
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged tools, with the staged library: db_load builds a B-tree
	-- database from key/value lines, db_verify checks it, and db_dump
	-- prints the records back.
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		b="$ROOT/usr/bin"
		test -f "$ROOT/usr/include/db.h"
		"$b/db_dump" -V | grep -q "Berkeley DB $VER"
		w="$(mktemp -d "$PWD/db-test.XXXXXX")"
		printf 'apple\nred\nbanana\nyellow\n' | "$b/db_load" -T -t btree "$w/fruit.db"
		"$b/db_verify" "$w/fruit.db"
		"$b/db_dump" -p "$w/fruit.db" > "$w/dump"
		grep -qx ' banana' "$w/dump"
		grep -qx ' yellow' "$w/dump"
		test "$(grep -c '^ ' "$w/dump")" = 4
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
