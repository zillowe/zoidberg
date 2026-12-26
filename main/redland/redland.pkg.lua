local version = ZOI.VERSION or "1.0.17"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Alpine Linux's sha512sums (Arch Linux pins the same tarball by
-- sha256). Arch also checks the release's signature, made with Dave
-- Beckett's DSA key, whose self-signatures use SHA-1, which Zoi's
-- verifier refuses (as for @main/raptor): pinned by hash only.
local sha512 =
	"363323ffc9e75d4f0e3a3b40952f6241fd0d8b9f46bfd4dd86cf0a5162de35257a8b70ce408a6083c03ba7c388982231a3774e5e9024b262ebb02968f778b850"

-- Redland, the RDF library (models, storage, queries through Rasqal,
-- parsing through Raptor) behind LibreOffice's RDF document metadata,
-- built and split as Arch Linux does: a release build against the
-- system's Raptor and Rasqal, SQLite 3, no Berkeley DB (as Arch), Arch's
-- libtool change dropping the rpath (patches/rpath.diff), and the
-- storage modules in their own sub-packages:
--
--   main:               librdf, rdfproc, redland-db-upgrade and the
--                       manual pages (the memory, file and hashes stores
--                       are built in)
--   dev:                the headers, .so link, pkg-config file,
--                       redland-config and the gtk-doc reference
--   storage-mysql:      the MySQL/MariaDB store (Arch's
--                       redland-storage-mysql)
--   storage-postgresql: the PostgreSQL store
--   storage-sqlite:     the SQLite store
--   storage-virtuoso:   the Virtuoso (ODBC) store

local stores = { "mysql", "postgresql", "sqlite", "virtuoso" }

local sub_packages = { "main", "dev" }
local sub_bins = { main = { "rdfproc", "redland-db-upgrade" }, dev = { "redland-config" } }
local sub_provides = { main = { "librdf.so" }, dev = {} }
for _, s in ipairs(stores) do
	table.insert(sub_packages, "storage-" .. s)
	sub_bins["storage-" .. s] = {}
	sub_provides["storage-" .. s] = {}
end

metadata({
	name = "redland",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library that provides a high-level interface to RDF data",
	website = "https://librdf.org/",
	git = "https://github.com/dajobe/librdf",
	license = "LGPL-2.1-or-later OR Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dave Beckett",
		website = "https://www.dajobe.org/",
	},
	sub_packages = sub_packages,
	main_subs = { "main" },
	sub_bins = sub_bins,
	sub_provides = sub_provides,
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "librdf.so.0" },
			commands = { "rdfproc" },
			hints = { dnf = "redland", pacman = "redland", apt = "librdf0t64" },
		},
	},
	tags = { "c", "cli", "library", "rdf" },
	sources = {
		{
			url = "https://download.librdf.org/source/redland-" .. version .. ".tar.gz",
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
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/mariadb-connector-c",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/postgresql:libs",
					"zoi:@core/sqlite",
					"zoi:@core/unixodbc",
					"zoi:@main/raptor:dev",
					"zoi:@main/rasqal:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					-- libltdl, which loads the storage modules.
					"zoi:@core/libtool",
					"zoi:@main/raptor",
					"zoi:@main/rasqal",
				},
			},
			dev = {
				required = {
					"zoi:@main/raptor:dev",
					"zoi:@main/rasqal:dev",
					"zoi:@main/redland",
				},
			},
			["storage-mysql"] = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/mariadb-connector-c",
					"zoi:@main/redland",
				},
			},
			["storage-postgresql"] = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/postgresql:libs",
					"zoi:@main/redland",
				},
			},
			["storage-sqlite"] = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/sqlite",
					"zoi:@main/redland",
				},
			},
			["storage-virtuoso"] = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/unixodbc",
					"zoi:@main/rasqal",
					"zoi:@main/redland",
				},
			},
		},
	},
})

local src = "redland-" .. version
local dev_files = {
	"usr/bin/redland-config",
	"usr/include",
	"usr/lib/librdf.so",
	"usr/lib/pkgconfig",
	"usr/share/gtk-doc",
	"usr/share/man/man1/redland-config.1*",
}

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--enable-release",
			"--disable-static",
			"--with-raptor=system",
			"--with-rasqal=system",
			"--with-sqlite=3",
			"--with-bdb=no",
		})
		sh.run([[cd "$SRC" && patch -Np0 -i "$PKGLUADIR/patches/rpath.diff"]], { SRC = src })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/lib/redland" })
	elseif sub == "dev" then
		files.keep(dev_files)
	else
		local store = sub:gsub("^storage%-", "")
		files.keep({ "usr/lib/redland/librdf_storage_" .. store .. ".so" })
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LIB")
	zlicense(src .. "/LICENSE.txt")
	zlicense(src .. "/LICENSE-2.0.txt")
end

-- The library each storage module must link.
local store_libs = {
	mysql = "libmariadb",
	postgresql = "libpq",
	sqlite = "libsqlite3",
	virtuoso = "libodbc",
}

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's tests (Arch Linux runs none), then rdfproc parsing a
		-- Turtle file into the in-memory store and printing it.
		sh.run(
			[[
			# Into a file: the tests write bytes that are not UTF-8, at which
			# Zoi 1.39 stops reading a command's output.
			# rdf_parser_test is known to fail: raptor 2.0.16's Turtle parser
			# cannot be used twice (fixed upstream after it, 1c7f9675).
			make -C "$SRC" check XFAIL_TESTS=rdf_parser_test > redland-check.log 2>&1 ||
				{ iconv -c -f UTF-8 -t UTF-8 redland-check.log || true; exit 1; }
			printf '@prefix e: <http://example.org/> .\ne:a e:name "office" .\n' > redland-test.ttl
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/rdfproc" -s memory test \
				parse "file://$PWD/redland-test.ttl" turtle
			rm redland-test.ttl
			test ! -e "$ROOT/usr/lib/redland"
		]],
			{ SRC = src }
		)
	elseif sub == "dev" then
		sh.run(
			[[
			test -f "$ROOT/usr/include/redland.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion redland)" = "$VER"
		]],
			{ VER = version }
		)
	else
		local store = sub:gsub("^storage%-", "")
		sh.run(
			[[
			m="$ROOT/usr/lib/redland/librdf_storage_$STORE.so"
			test -e "$m"
			readelf -d "$m" | grep -q "$LIB"
		]],
			{ STORE = store, LIB = store_libs[store] }
		)
	end
	return true
end
