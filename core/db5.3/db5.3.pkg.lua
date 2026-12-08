local version = ZOI.VERSION or "5.3.28"
local sha512 = "e91bbe550fc147a8be7e69ade86fdb7066453814971b2b0223f7d17712bd029a8eff5b2b6b238042ff6ec1ffa6879d44cb95c5645a922fee305c26c3eeaee090"
-- Oracle publishes no signature for Berkeley DB releases. The tarball is
-- pinned by hash; the hash matches Gentoo's Manifest (sha512), whose
-- BLAKE2b matches Arch Linux's b2sum.

metadata({
	name = "db5.3",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "The Berkeley DB embedded database system v5.3",
	website = "https://www.oracle.com/database/technologies/related/berkeleydb.html",
	license = "Sleepycat",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Oracle",
		website = "https://www.oracle.com",
	},
	-- As in Arch Linux, the tools go to /usr/bin/db5.3 and the unversioned
	-- development libraries to /usr/lib/db5.3, so they do not clash with
	-- the current Berkeley DB (core/db); nothing is linked into the PATH.
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "library", "database" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/curl",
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
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	-- Arch Linux's patches, in Arch's order (upstream and distribution
	-- fixes, among them CVE-2019-2708), after refreshing the 2013
	-- config.guess and config.sub; configure is then regenerated with
	-- upstream's script, since the patches change the autoconf macros.
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://download.oracle.com/berkeley-db/db-$VER.tar.gz" \
			-o "db-$VER.tar.gz"
		echo "$SHA512  db-$VER.tar.gz" | sha512sum -c -
		tar -xf "db-$VER.tar.gz"
		cd "db-$VER"
		cp /usr/share/autoconf/build-aux/config.guess \
			/usr/share/autoconf/build-aux/config.sub dist/
		for p in \
			db-5.3.21-memp_stat-upstream-fix.patch \
			db-5.3.21-mutex_leak.patch \
			db-5.3.28-lemon_hash.patch \
			db-5.3.28_cve-2019-2708.patch \
			db-5.3.28-mmap-high-cpu-usage.patch \
			db-5.3.28-atomic_compare_exchange.patch \
			db-5.3.28-fcntl-mutexes-bdb4.8.patch \
			db-5.3.28-tls-configure.patch; do
			patch -Np1 -i "$PKGLUADIR/patches/$p"
		done
		cd dist
		./s_config
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD.
	cmd(
		[[
		cd "db-$VER/build_unix"
		export CFLAGS="${CFLAGS:-} -std=gnu99"
		../dist/configure \
			--prefix=/usr \
			--bindir=/usr/bin/db5.3 \
			--includedir=/usr/include/db5.3 \
			--enable-compat185 \
			--enable-shared \
			--disable-static \
			--enable-cxx \
			--enable-dbm \
			--enable-stl
		make -j"$(nproc)" LIBSO_LIBS=-lpthread
	]],
		opts
	)
end

function package()
	-- As Arch Linux: the unversioned library links move to /usr/lib/db5.3,
	-- without the HTML documentation and libtool archives (makepkg's
	-- !libtool).
	cmd(
		[[
		make -C "db-$VER/build_unix" DESTDIR="$ROOT" install
		install -d "$ROOT/usr/lib/db5.3"
		rm "$ROOT/usr/lib/libdb.so"
		rm "$ROOT/usr/lib/libdb_cxx.so"
		rm "$ROOT/usr/lib/libdb_stl.so"
		ln -s ../libdb-5.3.so "$ROOT/usr/lib/db5.3/libdb.so"
		ln -s ../libdb_cxx-5.3.so "$ROOT/usr/lib/db5.3/libdb_cxx.so"
		ln -s ../libdb_stl-5.3.so "$ROOT/usr/lib/db5.3/libdb_stl.so"
		rm -r "$ROOT/usr/docs"
		find "$ROOT/usr/lib" -name '*.la' -delete
	]],
		opts
	)

	zlicense("db-" .. version .. "/LICENSE")
end

function test()
	-- The staged library, not one the build host may have installed.
	cmd(
		[[
		test -f "$ROOT/usr/include/db5.3/db.h"
		test -L "$ROOT/usr/lib/db5.3/libdb.so"
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/db5.3/db_dump" -V \
			| grep -q "Berkeley DB $VER"
	]],
		opts
	)
	return true
end
