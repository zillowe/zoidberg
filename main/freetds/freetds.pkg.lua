local version = ZOI.VERSION or "1.6.5"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash is Arch Linux's PKGBUILD's
-- (SHA256: no SHA512 is published for this release). Upstream signs
-- nothing (it publishes MD5 sums only).
local sha256 = "503b357ccc3fd7ed1531c0b658f92d248e54906098eeab6f3f231adab1c232d5"

-- As Arch Linux builds it: the TDS protocol libraries (db-lib with
-- Microsoft's db-lib API, ct-lib), the ODBC driver (for unixODBC), the
-- command-line tools (tsql, bsqldb, freebcp, ...), with Kerberos (GSSAPI)
-- logins and OpenSSL for encrypted connections, its configuration in
-- /etc/freetds; libtool links with --as-needed. Static libraries are not
-- built (Arch Linux removes them). Upstream's tests need a database
-- server: test() checks the staged tools' compile-time settings instead.
-- Qt 5's TDS SQL driver (@main/kde/qt5-base:tds) links db-lib.
--   main: the libraries, the ODBC driver, the tools, configuration and
--         manual pages
--   dev:  the headers and the .so links

metadata({
	name = "freetds",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for accessing Sybase and MS SQL Server databases",
	website = "https://www.freetds.org/",
	git = "https://github.com/FreeTDS/freetds",
	license = "GPL-2.0-only AND LGPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The FreeTDS contributors",
		website = "https://www.freetds.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "bsqldb", "bsqlodbc", "datacopy", "defncopy", "fisql", "freebcp", "osql", "tdspool", "tsql" },
		dev = {},
	},
	sub_provides = {
		main = { "libct.so", "libsybdb.so", "libtdsodbc.so" },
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
			libs = { "libsybdb.so.5", "libct.so.4" },
			commands = { "tsql" },
			hints = { dnf = "freetds", pacman = "freetds", apt = "freetds-bin" },
		},
	},
	sub_backup = {
		main = {
			"${usrroot}/etc/freetds/freetds.conf",
			"${usrroot}/etc/freetds/locales.conf",
			"${usrroot}/etc/freetds/pool.conf",
		},
	},
	tags = { "c", "library", "database", "sql", "mssql", "sybase", "odbc", "cli" },
	sources = {
		{
			url = "https://www.freetds.org/files/stable/freetds-" .. version .. ".tar.bz2",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/krb5",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/readline",
					"zoi:@core/unixodbc",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/krb5",
					"zoi:@core/openssl",
					"zoi:@core/readline",
					"zoi:@core/unixodbc",
				},
			},
			dev = {
				required = {
					"zoi:@main/freetds",
				},
			},
		},
	},
})

local src = "freetds-" .. version
local dev_files = { "usr/include", "usr/lib/libct.so", "usr/lib/libsybdb.so" }

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc/freetds",
			"--disable-static",
			"--enable-msdblib",
			"--enable-krb5",
			"--with-unixodbc=/usr",
			"--with-openssl",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING.txt")
	zlicense(src .. "/COPYING_LIB.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged tsql reports the version and the features Arch Linux
		-- builds with; db-lib links Kerberos and OpenSSL.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			conf="$("$ROOT/usr/bin/tsql" -C)"
			echo "$conf" | grep -q "Version: freetds v$VER"
			echo "$conf" | grep -q 'freetds.conf directory: /etc/freetds'
			echo "$conf" | grep -q 'MS db-lib source compatibility: yes'
			echo "$conf" | grep -q 'unixodbc: yes'
			echo "$conf" | grep -q 'Kerberos: yes'
			echo "$conf" | grep -q 'OpenSSL: yes'
			readelf -d "$ROOT/usr/lib/libsybdb.so.5" | grep -q 'libssl'
			test -f "$ROOT/usr/lib/libtdsodbc.so"
			test -f "$ROOT/etc/freetds/freetds.conf"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/sybdb.h"
			test -f "$ROOT/usr/include/ctpublic.h"
			test -L "$ROOT/usr/lib/libsybdb.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
