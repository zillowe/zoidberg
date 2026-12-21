local version = ZOI.VERSION or "1.6.6"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The ASF's release tarball; the hash matches Arch Linux's PKGBUILD
-- (sha256; no sha512 is published for 1.6.6), and the tarball is checked
-- against its signature with the key of Eric Covener, who signed this
-- release (listed by Arch Linux).
local sha256 = "aa77dd25f036731b7246abbfbebe6cc813b42799b62c874bc82bd4e1f90f2918"
local signing_keys = { "65B2D44FE74BD5E3DE3AC3F082781DE46D5954FA" }

-- The Apache Portable Runtime utility library, as Arch Linux builds it:
-- libaprutil-1 (XML through Expat, crypt through libxcrypt, hooks, buckets,
-- URI, memcache, redis) and its loadable drivers: crypto through OpenSSL
-- and NSS, LDAP (OpenLDAP), DBM through GDBM and Berkeley DB, and the DBD
-- SQL drivers for SQLite 3, PostgreSQL, MariaDB/MySQL and ODBC (each loaded
-- on demand; their libraries are optional, as in Arch), with Arch Linux's
-- patch disabling NSS tests that fail (patches/), built with -std=gnu89 as
-- Arch. Upstream's tests (make check) run in test() as Arch Linux runs
-- them.
--   main: the library and its drivers
--   dev:  headers, apu-1-config, .so link, pkg-config file

metadata({
	name = "apr-util",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "The Apache Portable Runtime utility library",
	website = "https://apr.apache.org/",
	git = "https://github.com/apache/apr-util",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Apache Software Foundation",
		website = "https://apr.apache.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = { "apu-1-config" },
	},
	sub_provides = {
		main = { "libaprutil-1.so" },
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
			libs = { "libaprutil-1.so.0" },
			hints = { dnf = "apr-util", pacman = "apr-util", apt = "libaprutil1t64" },
		},
	},
	tags = { "c", "library", "apache" },
	sources = {
		{
			url = {
				"https://archive.apache.org/dist/apr/apr-util-" .. version .. ".tar.bz2",
				"https://downloads.apache.org/apr/apr-util-" .. version .. ".tar.bz2",
			},
			sha256 = sha256,
			sig = ".asc",
			keys = signing_keys,
		},
		{ path = "patches/disable-failing-nss-tests.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/db",
					"zoi:@core/expat",
					"zoi:@core/gcc",
					"zoi:@core/gdbm",
					"zoi:@core/libxcrypt",
					"zoi:@core/make",
					"zoi:@core/mariadb-connector-c",
					"zoi:@core/nss",
					"zoi:@core/openldap",
					"zoi:@core/openssl",
					"zoi:@core/patch",
					"zoi:@core/postgresql",
					"zoi:@core/python",
					"zoi:@core/sqlite",
					"zoi:@core/unixodbc",
					"zoi:@main/apr:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/expat",
					"zoi:@core/glibc",
					"zoi:@core/libxcrypt",
					"zoi:@main/apr",
				},
				optional = {
					"zoi:@core/db",
					"zoi:@core/gdbm",
					"zoi:@core/mariadb-connector-c",
					"zoi:@core/nss",
					"zoi:@core/openldap:libs",
					"zoi:@core/openssl",
					"zoi:@core/postgresql:libs",
					"zoi:@core/sqlite",
					"zoi:@core/unixodbc",
				},
			},
			dev = {
				required = {
					"zoi:@main/apr:dev",
					"zoi:@main/apr-util",
				},
			},
		},
	},
})

local src = "apr-util-" .. version
local dev_files = {
	"usr/bin/apu-1-config",
	"usr/include",
	"usr/lib/libaprutil-1.so",
	"usr/lib/pkgconfig",
	"usr/lib/aprutil.exp",
}

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i ../disable-failing-nss-tests.patch]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run([[
			cd "$SRC"
			export CFLAGS="${CFLAGS:-} -std=gnu89"
			./configure --prefix=/usr \
				--with-apr=/usr \
				--with-ldap \
				--with-crypto \
				--with-gdbm=/usr \
				--with-sqlite3=/usr \
				--with-nss=/usr \
				--with-odbc=/usr \
				--with-berkeley-db=/usr \
				--with-pgsql=/usr \
				--with-mysql=/usr \
				--with-openssl=/usr
		]], { SRC = src })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (serially, as Arch Linux), then the staged
		-- library and drivers.
		main = [[
			make -C "$SRC" -j1 check
			test -e "$ROOT/usr/lib/libaprutil-1.so.0"
			for d in crypto_openssl crypto_nss ldap dbd_sqlite3 dbd_pgsql dbd_mysql \
				dbd_odbc dbm_db dbm_gdbm; do
				ls "$ROOT"/usr/lib/apr-util-1/apr_$d-1.so >/dev/null
			done
		]],
		dev = [[
			test -f "$ROOT/usr/include/apr-1/apu.h"
			"$ROOT/usr/bin/apu-1-config" --version | grep -qF "$VER"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion apr-util-1)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
