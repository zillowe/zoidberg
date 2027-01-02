local version = ZOI.VERSION or "13.3.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball from upstream's archive (it carries the git
-- submodules: wsrep-lib, RocksDB, libmarias3, Connector/C, ...). The hash
-- is upstream's published sha512sums.txt for 13.1.2; the tarball is checked
-- against its signature. (Arch Linux builds the signed git tag.)
local sha512 =
	"4271cd613eb429048dad96ae9e0bf837fac6b2b85a12048115bce75843c09d53d32f56d42132a1785615c8403f3e3b828f64cfe02f1c8671f1da4393b27f006b"
-- MariaDB's release signing key (Arch Linux's validpgpkeys), the copy
-- @core/mariadb-connector-c uses.
local signing_key = "177F4010FE56CA3336300305F1656F24C74CD1D8"

-- The MariaDB server and client tools, as Arch Linux builds them (its
-- options and its patches, patches/0001: the data directory created by
-- systemd-tmpfiles, a locked system account, mariadb-install-db aware of
-- being packaged; its systemd drop-ins preloading jemalloc and giving the
-- server a private /tmp). Akonadi (@main/kde/akonadi) can keep its data in
-- a private MariaDB server.
-- The client library is @core/mariadb-connector-c's (libmariadb, the
-- headers in /usr/include/mysql, mariadb_config/mysql_config, libmariadb.pc
-- and its plugins in /usr/lib/mariadb/plugin): the copy MariaDB's tree
-- builds of it is dropped from every sub-package, as Arch Linux's server
-- package leaves those files to mariadb-libs, so nothing here conflicts
-- with it. The programs from this tree link the library statically and look
-- for client plugins in /usr/lib/mysql/plugin, so those plugins come with
-- `clients`.
-- Sub-packages, after Arch Linux's split:
--   main:    the server (mariadbd, its plugins and storage engines, the
--            server tools, mariadb-backup, the Galera SST scripts, systemd
--            units, sysusers and tmpfiles files, configuration); Arch's
--            mariadb
--   clients: mariadb, mariadb-dump, mariadb-admin and the other client
--            programs, with their client plugins; Arch's mariadb-clients
--   pam:     the PAM authentication plugin, its setuid helper and
--            pam_user_map; Arch's mariadb-pam
--   libs:    libmariadbd, the embedded server (Arch ships it in
--            mariadb-libs)
--   dev:     the server and plugin headers (/usr/include/mysql/server),
--            the embedded server's .so links, mariadb.pc, mysql.m4 and the
--            plugin CMake package
--   mytop:   mytop, the top clone for MariaDB (Perl, on DBD::MariaDB);
--            Arch's mariadb-mytop
-- Galera, the cluster provider the wsrep SST scripts and
-- galera_new_cluster work with, is @main/galera (optional, as Arch Linux's
-- optdepends). Not packaged: python-mysqlclient (for myrocks_hotbackup),
-- which Arch Linux lists as optional. Upstream's test suite (mtr) takes hours and Arch Linux does not
-- run it; test() starts a throwaway server on the staged files instead.

-- The client programs (and their manual pages) that go to `clients`, as
-- Arch Linux's mariadb-clients (its `make -C build/client install`).
local client_bins = {
	"mariadb",
	"mariadb-admin",
	"mariadb-binlog",
	"mariadb-check",
	"mariadb-conv",
	"mariadb-dump",
	"mariadb-import",
	"mariadb-plugin",
	"mariadb-show",
	"mariadb-slap",
	"mariadb-test",
	"mariadb-upgrade",
	"mysql",
	"mysql_plugin",
	"mysql_upgrade",
	"mysqladmin",
	"mysqlbinlog",
	"mysqlcheck",
	"mysqldump",
	"mysqlimport",
	"mysqlshow",
	"mysqlslap",
	"mysqltest",
}
-- The client-side plugins of the programs above (Arch Linux's
-- mariadb-libs has them).
local client_plugins = {
	"auth_gssapi_client",
	"caching_sha2_password",
	"client_ed25519",
	"dialog",
	"mysql_clear_password",
	"parsec",
	"sha256_password",
	"zstd",
}

metadata({
	name = "mariadb",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Fast SQL database server, derived from MySQL",
	website = "https://mariadb.org/",
	git = "https://github.com/MariaDB/server",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The MariaDB Foundation and MariaDB plc",
		website = "https://mariadb.org/",
	},
	sub_packages = { "main", "clients", "pam", "libs", "dev", "mytop" },
	main_subs = { "main", "clients" },
	sub_bins = {
		main = {
			"aria_chk",
			"aria_dump_log",
			"aria_ftdump",
			"aria_pack",
			"aria_read_log",
			"aria_s3_copy",
			"galera_new_cluster",
			"galera_recovery",
			"innochecksum",
			"mariabackup",
			"mariadb-access",
			"mariadb-backup",
			"mariadb-client-test",
			"mariadb-client-test-embedded",
			"mariadb-convert-table-format",
			"mariadb-dumpslow",
			"mariadb-embedded",
			"mariadb-find-rows",
			"mariadb-fix-extensions",
			"mariadb-hotcopy",
			"mariadb-install-db",
			"mariadb-ldb",
			"mariadb-migrate-config-file",
			"mariadb-secure-installation",
			"mariadb-service-convert",
			"mariadb-setpermission",
			"mariadb-test-embedded",
			"mariadb-tzinfo-to-sql",
			"mariadb-waitpid",
			"mariadbd",
			"mariadbd-multi",
			"mariadbd-safe",
			"mariadbd-safe-helper",
			"mbstream",
			"msql2mysql",
			"my_print_defaults",
			"myisam_ftdump",
			"myisamchk",
			"myisamlog",
			"myisampack",
			"myrocks_hotbackup",
			"mysql_client_test",
			"mysql_client_test_embedded",
			"mysql_convert_table_format",
			"mysql_embedded",
			"mysql_find_rows",
			"mysql_fix_extensions",
			"mysql_install_db",
			"mysql_ldb",
			"mysql_secure_installation",
			"mysql_setpermission",
			"mysql_tzinfo_to_sql",
			"mysql_waitpid",
			"mysqlaccess",
			"mysqld",
			"mysqld_multi",
			"mysqld_safe",
			"mysqld_safe_helper",
			"mysqldumpslow",
			"mysqlhotcopy",
			"mysqltest_embedded",
			"perror",
			"replace",
			"resolve_stack_dump",
			"resolveip",
			"sst_dump",
			"test-connect-t",
			"wsrep_sst_backup",
			"wsrep_sst_common",
			"wsrep_sst_mariabackup",
			"wsrep_sst_mysqldump",
			"wsrep_sst_rsync",
			"wsrep_sst_rsync_wan",
		},
		clients = client_bins,
		pam = {},
		libs = {},
		dev = {},
		mytop = { "mytop" },
	},
	sub_provides = {
		main = {},
		clients = {},
		pam = {},
		libs = { "libmariadbd.so" },
		dev = {},
		mytop = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own packages stand in for these
	-- (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			files = { "/usr/bin/mariadbd" },
			hints = { dnf = "mariadb-server", pacman = "mariadb" },
		},
		clients = {
			files = { "/usr/bin/mariadb" },
			hints = { dnf = "mariadb", pacman = "mariadb-clients" },
		},
		libs = {
			libs = { "libmariadbd.so.19" },
			hints = { dnf = "mariadb-embedded", pacman = "mariadb-libs" },
		},
		mytop = {
			commands = { "mytop" },
			hints = { pacman = "mariadb-mytop" },
		},
	},
	tags = { "database", "sql", "mysql", "mariadb", "server" },
	ci = { tags = { ["linux-amd64"] = "saas-linux-2xlarge-amd64", linux = "saas-linux-2xlarge-amd64" }, timeout = "5h" },
	sources = {
		{
			url = "https://archive.mariadb.org/mariadb-" .. version .. "/source/mariadb-" .. version .. ".tar.gz",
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
					"zoi:@core/bison",
					"zoi:@core/bzip2",
					"zoi:@core/cmake",
					"zoi:@core/cracklib",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/jemalloc",
					"zoi:@core/krb5",
					"zoi:@core/liburing",
					"zoi:@core/libxcrypt",
					"zoi:@core/libxml2",
					"zoi:@core/lz4",
					"zoi:@core/ncurses",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/pam",
					"zoi:@core/patch",
					"zoi:@core/pcre2",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					-- The OQGraph engine.
					"zoi:@main/boost:dev",
					"zoi:@main/judy:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/coreutils",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/jemalloc",
					"zoi:@core/liburing",
					"zoi:@core/libxcrypt",
					"zoi:@core/libxml2",
					"zoi:@core/lz4",
					"zoi:@core/openssl",
					"zoi:@core/pcre2",
					"zoi:@core/systemd:libs",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					"zoi:@main/mariadb:clients",
					"zoi:@main/mariadb:libs",
				},
				optional = {
					"zoi:@core/cracklib: for the cracklib password check plugin",
					"zoi:@core/curl: for the S3 storage engine (ha_s3)",
					"zoi:@core/krb5: for GSSAPI authentication",
					"zoi:@core/xz: for the LZMA compression provider",
					"zoi:@main/galera: for MariaDB cluster with Galera WSREP",
					"zoi:@main/judy: for the OQGraph (Open Query GRAPH) engine",
					"zoi:@main/mariadb:pam: for PAM authentication",
				},
			},
			clients = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/ncurses",
					"zoi:@core/openssl",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
				optional = {
					"zoi:@core/krb5: for GSSAPI authentication",
				},
			},
			pam = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/pam",
					"zoi:@main/mariadb",
				},
			},
			libs = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/liburing",
					"zoi:@core/libxcrypt",
					"zoi:@core/openssl",
					"zoi:@core/pcre2",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
			dev = {
				required = {
					-- mysql.h and the client library the headers build on.
					"zoi:@core/mariadb-connector-c",
					"zoi:@main/mariadb:libs",
				},
			},
			mytop = {
				required = {
					"zoi:@core/perl",
					"zoi:@core/perl/term-readkey",
					"zoi:@main/perl/dbd-mariadb",
				},
			},
		},
	},
	-- mytop's modules, for its compile check.
	test = {
		required = {
			"zoi:@core/perl/term-readkey",
			"zoi:@main/perl/dbd-mariadb",
		},
	},
})

service({
	units = {
		systemd = { "mariadb.service" },
	},
})

local src = "mariadb-" .. version
-- The files of the other sub-packages, by sub-package; `main` keeps the
-- rest.
local client_files = {}
for _, b in ipairs(client_bins) do
	table.insert(client_files, "usr/bin/" .. b)
	table.insert(client_files, "usr/share/man/man1/" .. b .. ".1*")
end
for _, p in ipairs(client_plugins) do
	table.insert(client_files, "usr/lib/mysql/plugin/" .. p .. ".so")
end
local pam_files = {
	"etc/security/user_map.conf",
	"usr/lib/mysql/plugin/auth_pam.so",
	"usr/lib/mysql/plugin/auth_pam_tool_dir",
	"usr/lib/mysql/plugin/auth_pam_v1.so",
	"usr/lib/security/pam_user_map.so",
}
local libs_files = {
	"usr/lib/libmariadbd.so.*",
}
local dev_files = {
	"usr/include",
	"usr/lib/libmariadbd.so",
	"usr/lib/libmysqld.so",
	"usr/lib/pkgconfig",
	"usr/share/aclocal",
	"usr/share/cmake",
}
local mytop_files = {
	"usr/bin/mytop",
	"usr/share/man/man1/mytop.1*",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -Np1 -i "$p"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		-- Arch Linux's options. The server uses malloc_usable_size, which
		-- _FORTIFY_SOURCE=3 does not allow: level 2, as Arch Linux does.
		sh.run(
			[[
			export CFLAGS="${CFLAGS:-}" CXXFLAGS="${CXXFLAGS:-}"
			export CFLAGS="${CFLAGS/_FORTIFY_SOURCE=3/_FORTIFY_SOURCE=2}"
			export CXXFLAGS="${CXXFLAGS/_FORTIFY_SOURCE=3/_FORTIFY_SOURCE=2}"
			cmake -S "$SRC" -B build -G Ninja -Wno-dev \
				-DCOMPILATION_COMMENT="Zoidberg" \
				-DCMAKE_BUILD_TYPE=RelWithDebInfo \
				-DINSTALL_SYSCONFDIR=/etc \
				-DINSTALL_SYSCONF2DIR=/etc/my.cnf.d \
				-DINSTALL_RUNDIR=/run \
				-DINSTALL_UNIX_ADDRDIR=/run/mysqld/mysqld.sock \
				-DCMAKE_INSTALL_PREFIX=/usr \
				-DINSTALL_SCRIPTDIR=bin \
				-DINSTALL_INCLUDEDIR=include/mysql \
				-DINSTALL_PLUGINDIR=lib/mysql/plugin \
				-DINSTALL_SYSTEMD_UNITDIR=lib/systemd/system/ \
				-DINSTALL_SYSTEMD_SYSUSERSDIR=lib/sysusers.d/ \
				-DINSTALL_SYSTEMD_TMPFILESDIR=lib/tmpfiles.d/ \
				-DINSTALL_SHAREDIR=share \
				-DINSTALL_SUPPORTFILESDIR=share/mysql \
				-DINSTALL_MYSQLSHAREDIR=share/mysql \
				-DINSTALL_DOCREADMEDIR=share/doc/mariadb \
				-DINSTALL_DOCDIR=share/doc/mariadb \
				-DINSTALL_MANDIR=share/man \
				-DMYSQL_DATADIR=/var/lib/mysql \
				-DDEFAULT_CHARSET=utf8mb4 \
				-DDEFAULT_COLLATION=utf8mb4_unicode_ci \
				-DENABLED_LOCAL_INFILE=OFF \
				-DPLUGIN_EXAMPLE=NO \
				-DPLUGIN_FEDERATED=NO \
				-DPLUGIN_FEEDBACK=NO \
				-DWITH_EMBEDDED_SERVER=ON \
				-DWITH_EXTRA_CHARSETS=complex \
				-DWITH_JEMALLOC=ON \
				-DWITH_LIBWRAP=OFF \
				-DWITH_PCRE2=system \
				-DWITH_READLINE=ON \
				-DWITH_SSL=system \
				-DWITH_SYSTEMD=yes \
				-DWITH_UNIT_TESTS=OFF \
				-DWITH_ZLIB=system
			cmake --build build -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	sh.run([[
		cd "$ROOT"
		# Connector/C's files (@core/mariadb-connector-c has them): the
		# client library, its headers, mariadb_config and its pkg-config file
		# and manual pages. The server headers in include/mysql/server stay.
		rm -f usr/bin/mariadb_config usr/bin/mariadb-config usr/bin/mysql_config
		rm -f usr/lib/libmariadb.so* usr/lib/libmysqlclient*.so usr/lib/*.a
		rm -f usr/lib/pkgconfig/libmariadb.pc
		rm -f usr/share/man/man1/mariadb_config.1* usr/share/man/man1/mariadb-config.1* usr/share/man/man1/mysql_config.1*
		find usr/include/mysql -mindepth 1 -maxdepth 1 ! -name server -exec rm -r {} +
		# As Arch Linux: no SysV init, logrotate or bootstrap pieces, no test
		# suite or benchmarks, groonga's documents with the rest, the
		# license texts where zlicense() puts them.
		rm -r etc/logrotate.d usr/bin/rcmysql
		rm usr/share/mysql/binary-configure usr/share/mysql/mysql.server usr/share/mysql/mysqld_multi.server
		rm -r usr/share/mysql/systemd usr/lib/systemd/system/mariadb@bootstrap.service.d
		rm -r usr/mariadb-test usr/sql-bench
		rm -f usr/share/man/man1/mysql-test-run.pl.1*
		rm -f usr/share/doc/mariadb/COPYING*
		mv usr/share/groonga usr/share/groonga-normalizer-mysql usr/share/doc/mariadb/
		# The PAM pieces where PAM looks for them, as Arch Linux's mariadb-pam;
		# the helper runs setuid root.
		install -d -m755 usr/lib/security etc/security
		mv usr/share/pam_user_map.so usr/lib/security/
		mv usr/share/user_map.conf etc/security/
		chmod 4755 usr/lib/mysql/plugin/auth_pam_tool_dir/auth_pam_tool
		# Arch Linux's drop-ins: jemalloc preloaded, a private /tmp.
		for u in mariadb.service.d mariadb@.service.d; do
			install -d -m755 "usr/lib/systemd/system/$u"
			printf '%s\n' '# replace system malloc with jemalloc for better performance' '' '[Service]' \
				'Environment="LD_PRELOAD=/usr/lib/libjemalloc.so"' > "usr/lib/systemd/system/$u/Environment-jemalloc.conf"
			printf '%s\n' '# enable PrivateTmp for a little bit more security' '' '[Service]' \
				'PrivateTmp=true' > "usr/lib/systemd/system/$u/PrivateTmp.conf"
		done
	]])
	if sub == "main" then
		files.remove(client_files)
		files.remove(pam_files)
		files.remove(libs_files)
		files.remove(dev_files)
		files.remove(mytop_files)
	elseif sub == "clients" then
		files.keep(client_files)
	elseif sub == "pam" then
		files.keep(pam_files)
	elseif sub == "libs" then
		files.keep(libs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "mytop" then
		files.keep(mytop_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- Nothing of @core/mariadb-connector-c's in any sub-package.
	sh.run([[
		test ! -e "$ROOT/usr/lib/libmariadb.so.3"
		test ! -e "$ROOT/usr/lib/libmariadb.so"
		test ! -e "$ROOT/usr/include/mysql/mysql.h"
		test ! -e "$ROOT/usr/bin/mariadb_config"
		test ! -e "$ROOT/usr/bin/mysql_config"
		test ! -e "$ROOT/usr/lib/pkgconfig/libmariadb.pc"
		test ! -e "$ROOT/usr/lib/mariadb"
	]])
	local checks = {
		-- The staged server, units and Arch Linux's changes, then a
		-- throwaway server on them: a data directory made by
		-- mariadb-install-db, mariadbd on a private socket, a table written
		-- and read back with the client built alongside, and a clean
		-- shutdown.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/mariadbd" --version | grep -q "$VER"
			test -f "$ROOT/usr/lib/systemd/system/mariadb.service"
			grep -q LD_PRELOAD=/usr/lib/libjemalloc.so "$ROOT/usr/lib/systemd/system/mariadb.service.d/Environment-jemalloc.conf"
			test -f "$ROOT/usr/lib/systemd/system/mariadb@.service.d/PrivateTmp.conf"
			grep -q '^u! mysql' "$ROOT/usr/lib/sysusers.d/mariadb.conf"
			grep -q '^d /var/lib/mysql 0700 mysql mysql' "$ROOT/usr/lib/tmpfiles.d/mariadb.conf"
			test -f "$ROOT/etc/my.cnf"
			test -f "$ROOT/usr/lib/mysql/plugin/ha_rocksdb.so"
			test -f "$ROOT/usr/lib/mysql/plugin/ha_oqgraph.so"
			test ! -e "$ROOT/usr/bin/mariadb"
			test ! -e "$ROOT/usr/lib/mysql/plugin/auth_pam.so"
			test ! -e "$ROOT/usr/include"
			w="$(mktemp -d "$PWD/mariadb-test.XXXXXX")"
			me="$(id -un)"
			"$ROOT/usr/bin/mariadb-install-db" --no-defaults --user="$me" --basedir="$ROOT/usr" \
				--datadir="$w/data" --auth-root-authentication-method=socket >/dev/null
			"$ROOT/usr/bin/mariadbd" --no-defaults --user="$me" --basedir="$ROOT/usr" --datadir="$w/data" \
				--plugin-dir="$ROOT/usr/lib/mysql/plugin" --lc-messages-dir="$ROOT/usr/share/mysql" \
				--socket="$w/sock" --pid-file="$w/pid" --skip-networking --log-error="$w/err" &
			for i in $(seq 60); do [ -S "$w/sock" ] && break; sleep 1; done
			test -S "$w/sock" || { cat "$w/err"; exit 1; }
			c="build/client/mariadb"
			"$c" --no-defaults --socket="$w/sock" -u "$me" -e "CREATE DATABASE zoi; CREATE TABLE zoi.t (n INT) ENGINE=InnoDB; INSERT INTO zoi.t VALUES (41), (1);"
			test "$("$c" --no-defaults --socket="$w/sock" -u "$me" -N -e 'SELECT SUM(n) FROM zoi.t')" = 42
			build/client/mariadb-admin --no-defaults --socket="$w/sock" -u "$me" shutdown
			wait
			rm -rf "$w"
		]],
		clients = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/mariadb" --version | grep -q "$VER"
			"$ROOT/usr/bin/mariadb-dump" --version | grep -q "$VER"
			test -L "$ROOT/usr/bin/mysql"
			test -f "$ROOT/usr/lib/mysql/plugin/caching_sha2_password.so"
			ls "$ROOT"/usr/share/man/man1/mariadb.1* >/dev/null
			test ! -e "$ROOT/usr/bin/mariadbd"
		]],
		pam = [[
			test -u "$ROOT/usr/lib/mysql/plugin/auth_pam_tool_dir/auth_pam_tool"
			test -f "$ROOT/usr/lib/mysql/plugin/auth_pam.so"
			test -f "$ROOT/usr/lib/security/pam_user_map.so"
			test -f "$ROOT/etc/security/user_map.conf"
		]],
		libs = [[
			test -e "$ROOT/usr/lib/libmariadbd.so.19"
			readelf -d "$ROOT/usr/lib/libmariadbd.so.19" | grep -q 'SONAME.*libmariadbd\.so\.19'
			test ! -e "$ROOT/usr/lib/libmariadbd.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/mysql/server/mysql.h"
			test -f "$ROOT/usr/include/mysql/server/mysql/plugin.h"
			test -L "$ROOT/usr/lib/libmariadbd.so"
			test -f "$ROOT/usr/lib/pkgconfig/mariadb.pc"
			test -f "$ROOT/usr/share/aclocal/mysql.m4"
		]],
		-- The script compiles with its modules (DBI, DBD::MariaDB,
		-- Term::ReadKey) and connects through DBD::MariaDB.
		mytop = [[
			test -x "$ROOT/usr/bin/mytop"
			perl -c "$ROOT/usr/bin/mytop"
			grep -q 'DBI:MariaDB' "$ROOT/usr/bin/mytop"
			ls "$ROOT"/usr/share/man/man1/mytop.1* >/dev/null
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
