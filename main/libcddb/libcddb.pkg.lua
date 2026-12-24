local version = ZOI.VERSION or "1.3.2"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball (SourceForge); the hash matches Arch Linux's
-- PKGBUILD (sha512). Upstream signs nothing. patches/ holds Arch Linux's
-- patches (gnudb.org as the default server, the gettext macros fix, and
-- Alpine Linux's pointer types fix for GCC 14); their sha512s match the
-- PKGBUILD too.
local sha512 =
	"0e07e7d37f2013164d75b530a5528f54847271fd20f3b7bedb192a05d1f61dcf006d10dc2927efe155a01eddcc57b940bc31d8ac88d5dfc4f1a09771caa84e0a"

-- libcddb, the CDDB (FreeDB/gnudb) client library for audio CD metadata,
-- as Arch Linux builds it, with gnudb.org as the default server (FreeDB
-- is gone). VLC's audio CD access uses it (@main/vlc:plugin-cddb).
-- Split into main (the library and cddb_query) and dev (headers, .so
-- link and pkg-config file; Arch keeps them in the one package).

metadata({
	name = "libcddb",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library that implements the different protocols (CDDBP, HTTP, SMTP) to access data on a CDDB server",
	website = "https://libcddb.sourceforge.net/",
	git = "https://sourceforge.net/projects/libcddb/",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kris Verbeeck and the libcddb contributors",
		website = "https://libcddb.sourceforge.net/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "cddb_query" },
		dev = {},
	},
	sub_provides = {
		main = { "libcddb.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libcddb.so.2" },
			hints = { dnf = "libcddb", pacman = "libcddb", apt = "libcddb2" },
		},
	},
	tags = { "c", "library", "cd", "metadata", "cli" },
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/libcddb/libcddb-" .. version .. ".tar.bz2",
				"https://distfiles.gentoo.org/distfiles/6a/libcddb-" .. version .. ".tar.bz2",
			},
			sha512 = sha512,
		},
		{ path = "patches/libcddb-switch-default-server-to-gnudb.org.patch" },
		{ path = "patches/libcddb-pointer-types.patch" },
		{ path = "patches/libcddb-autotools-fix-undefinded-gettex-macros.patch" },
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
					"zoi:@core/gettext",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/libcddb",
				},
			},
		},
	},
})

local src = "libcddb-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libcddb.so",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			for p in libcddb-switch-default-server-to-gnudb.org.patch libcddb-pointer-types.patch \
				libcddb-autotools-fix-undefinded-gettex-macros.patch; do
				patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$p"
			done
			cd "$SRC" && autoreconf -fiv
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[rm -f "$ROOT"/usr/lib/*.la]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library computes a disc ID offline from a disc's track
		-- offsets, and defaults to gnudb.org.
		main = [==[
			cat > cddb-test.c <<'EOF'
#include <cddb/cddb.h>
#include <string.h>
int main(void) {
	cddb_disc_t *d = cddb_disc_new();
	int offsets[] = { 150, 20000, 40000 };
	for (int i = 0; i < 3; i++) {
		cddb_track_t *t = cddb_track_new();
		cddb_track_set_frame_offset(t, offsets[i]);
		cddb_disc_add_track(d, t);
	}
	cddb_disc_set_length(d, 800);
	if (!cddb_disc_calc_discid(d) || cddb_disc_get_discid(d) == 0) return 1;
	cddb_conn_t *c = cddb_new();
	int ok = c && strstr(cddb_get_server_name(c), "gnudb") != NULL;
	cddb_destroy(c);
	cddb_disc_destroy(d);
	return ok ? 0 : 2;
}
EOF
			# The headers and the .so link are in dev.
			cc -o cddb-test cddb-test.c -I"$SRC/include" "$ROOT"/usr/lib/libcddb.so.2
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./cddb-test
			test -x "$ROOT/usr/bin/cddb_query"
		]==],
		dev = [==[
			test -f "$ROOT/usr/include/cddb/cddb.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libcddb)" = "$VER"
		]==],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
