local version = ZOI.VERSION or "1.14.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local sh = REQUIRE("sh")
-- Upstream's release tarball, unsigned. Alpine Linux is at 1.13.3 and Arch
-- Linux pins 1.14.1 by sha256 only; this sha512 matches Gentoo's Manifest.
local sha512 =
	"d6e5f0e7fff896ac63525bcf01b06944388c6756889ac533dfaf416fd2e494953f31ede1a2352bdcf5018e2544b65eb3328a22f9233c50e01e0809a5bc6486cc"

-- Split as Arch Linux splits it:
--   main:       the libmaxminddb library (Arch's libmaxminddb)
--   mmdblookup: the lookup tool (Arch's mmdblookup)
-- No GeoIP2 databases: MaxMind's need an account, and Zoidberg packages
-- none (Arch's optional geoip2-database).

metadata({
	name = "libmaxminddb",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C library for the MaxMind DB file format (GeoIP2 databases)",
	website = "https://maxmind.github.io/libmaxminddb/",
	git = "https://github.com/maxmind/libmaxminddb",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "MaxMind, Inc.",
		website = "https://www.maxmind.com/",
	},
	sub_packages = { "main", "mmdblookup" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		mmdblookup = { "mmdblookup" },
	},
	sub_provides = {
		main = { "libmaxminddb.so" },
		mmdblookup = {},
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
			libs = { "libmaxminddb.so.0" },
			hints = { dnf = "libmaxminddb", pacman = "libmaxminddb", apt = "libmaxminddb0" },
		},
		mmdblookup = {
			commands = { "mmdblookup" },
			hints = { dnf = "libmaxminddb", pacman = "mmdblookup", apt = "mmdb-bin" },
		},
	},
	tags = { "c", "library", "geoip", "network" },
	sources = {
		{
			url = "https://github.com/maxmind/libmaxminddb/releases/download/" .. version .. "/libmaxminddb-" .. version .. ".tar.gz",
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
					-- Upstream's tests (Test::More harness).
					"zoi:@core/perl",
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
			mmdblookup = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libmaxminddb",
				},
			},
		},
	},
})

local src = "libmaxminddb-" .. version

-- The mmdblookup sub-package's files (relative to the staged root).
local lookup = { "usr/bin", "usr/share/man/man1" }

function build()
	autotools.configure(src, { "--disable-static" })
	autotools.as_needed(src)
	autotools.make(src)
end

function package(args)
	local sub = (args and args.sub) or "main"
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	if sub == "mmdblookup" then
		files.keep(lookup)
	else
		files.remove(lookup)
	end
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/NOTICE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's test suite, against the test databases in the
		-- tarball, once.
		main = [[
			make -C "$SRC" -j"$(nproc)" check
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libmaxminddb
			test -f "$ROOT/usr/include/maxminddb.h"
		]],
		-- A lookup in one of upstream's test databases.
		mmdblookup = [[
			db="$(find "$SRC/t/maxmind-db/test-data" -name 'GeoIP2-City-Test.mmdb' | head -n1)"
			LD_LIBRARY_PATH="$SRC/src/.libs" "$ROOT/usr/bin/mmdblookup" --file "$db" \
				--ip 81.2.69.160 country iso_code | grep -q '"GB"'
		]],
	}
	sh.run(checks[sub], { SRC = src })
	return true
end
