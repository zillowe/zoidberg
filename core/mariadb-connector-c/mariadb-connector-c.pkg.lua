local version = ZOI.VERSION or "3.4.12"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- The release tarball from upstream's archive. The hash is upstream's
-- published sha512sums.txt for 3.4.9, whose signature by the key below was
-- checked. (Alpine Linux builds GitHub's archive of the tag instead.)
local sha512 =
	"5d34f1c9aaece46d344b6f02a9aedf1fe22e5d1d4205d5071ff32caa904cf0d3c7b0465450cf7c33bca93122979821a5a8ed7b4ee0bb6fb0eb04ae0c3c08aaa1"
-- MariaDB's release signing key, as Arch Linux's validpgpkeys (mariadb).
local signing_key = "177F4010FE56CA3336300305F1656F24C74CD1D8"

-- The MariaDB client library (libmariadb), packaged on its own as Alpine
-- Linux does, rather than built from the whole MariaDB server tree as Arch
-- Linux's mariadb-libs is: that is the same library (the server bundles
-- this connector), without the server. Alpine Linux's layout: headers in
-- /usr/include/mysql, the MySQL compatibility names (libmysqlclient.so,
-- mysql_config, mysql_version.h) and the server's socket in /run/mysqld,
-- as Arch Linux's mariadb. Authentication plugins are loaded at run time:
-- the GSSAPI one needs krb5 (optional, as in Arch Linux). Upstream's tests
-- need a running server (Alpine Linux does not run them either).

metadata({
	name = "mariadb-connector-c",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "The MariaDB Native Client library (C driver)",
	website = "https://mariadb.com/docs/connectors/mariadb-connector-c",
	git = "https://github.com/mariadb-corporation/mariadb-connector-c",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "MariaDB Corporation and the MariaDB Connector/C contributors",
		website = "https://mariadb.org/",
	},
	bins = { "mariadb_config", "mariadb-config", "mysql_config" },
	provides = { "libmariadb.so", "libmysqlclient.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		libs = { "libmariadb.so.3" },
		hints = { dnf = "mariadb-connector-c", pacman = "mariadb-libs" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "database", "mariadb", "mysql" },
	sources = {
		{
			url = "https://archive.mariadb.org/connector-c-" .. version .. "/mariadb-connector-c-" .. version .. "-src.tar.gz",
			sha512 = sha512,
			sig = ".asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/krb5",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/openssl",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
		},
		optional = {
			"zoi:@core/krb5:for GSSAPI (Kerberos) authentication",
		},
	},
})

local src = "mariadb-connector-c-" .. version .. "-src"

function build()
	-- Alpine Linux's options; plugins that can be loaded at run time are
	-- (upstream's default; the GSSAPI one is built when krb5 is found). No
	-- curl, so no remote_io plugin (it only reads option files over HTTP).
	cmake.configure(src, "build", {
		"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
		-- Upstream adds -Werror unless this is set, and OpenSSL 4.1
		-- deprecates functions it uses.
		"-DCMAKE_COMPILE_WARNING_AS_ERROR=OFF",
		"-DINSTALL_LIBDIR=lib",
		"-DINSTALL_INCLUDEDIR=include/mysql",
		"-DINSTALL_MANDIR=share/man",
		"-DINSTALL_PLUGINDIR=lib/mariadb/plugin",
		"-DMARIADB_PORT=3306",
		"-DMARIADB_UNIX_ADDR=/run/mysqld/mysqld.sock",
		"-DWITH_EXTERNAL_ZLIB=ON",
		"-DWITH_MYSQLCOMPAT=ON",
		"-DWITH_SSL=OPENSSL",
		"-DWITH_UNIT_TESTS=OFF",
		"-DWITH_CURL=OFF",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	sh.run([[
		# No static libraries.
		rm "$ROOT"/usr/lib/*.a
		# The MySQL compatibility names, as Alpine and Arch Linux add them.
		ln -s mariadb_config "$ROOT/usr/bin/mariadb-config"
		ln -s mariadb_config "$ROOT/usr/bin/mysql_config"
		ln -s mariadb_version.h "$ROOT/usr/include/mysql/mysql_version.h"
	]])
	zlicense(src .. "/COPYING.LIB")
end

function test()
	-- No test suite without a server: the staged library's version, the
	-- compatibility names and the GSSAPI plugin.
	sh.run(
		[[
		test -L "$ROOT/usr/lib/libmysqlclient.so"
		test -f "$ROOT/usr/lib/pkgconfig/libmariadb.pc"
		test -f "$ROOT/usr/lib/mariadb/plugin/auth_gssapi_client.so"
		test -f "$ROOT/usr/include/mysql/mysql.h"
		"$ROOT/usr/bin/mariadb_config" --cc_version | grep -qxF "$VER"
		w="$(mktemp -d "$PWD/mariadb-test.XXXXXX")"
		cd "$w"
		# A client handle, through the MySQL compatibility name. (The client
		# version it reports is the server API level, not the connector's.)
		printf '#include <stdio.h>\n#include <mysql.h>\nint main(void) { MYSQL *m = mysql_init(NULL); if (!m) return 1; puts(mysql_get_client_info()); mysql_close(m); return 0; }\n' > t.c
		gcc -I"$ROOT/usr/include/mysql" t.c -o t -L"$ROOT/usr/lib" -lmysqlclient
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t | grep -q '^[0-9]'
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
