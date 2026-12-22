local version = ZOI.VERSION or "18.7"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- PostgreSQL releases are not signed (upstream publishes md5 and sha256
-- files only). The hash is Alpine Linux's (postgresql18 18.7 APKBUILD
-- sha512sums); upstream's postgresql-18.7.tar.bz2.sha256 and Arch Linux's
-- sha256 (441dfae4...) are for the same tarball.
local sha512 =
	"01222962db225e240f95da5857f591c023a4ae58c3080444bc5565f48de3bb7c7f89273ffd02ba829349891c103e031ca96fb147be0f3c3f8d1fdf67f6ada750"

-- As Arch Linux builds it, with its patches (the socket in
-- /run/postgresql, RPATH for PL/Perl), unit, sysusers and tmpfiles files,
-- and split as Arch Linux does: `libs` is Arch's postgresql-libs (libpq,
-- ECPG, the client programs such as psql and pg_dump, headers and
-- pg_config), which cyrus-sasl and other clients use
-- (`zoi:@core/postgresql:libs`); `main` is the server, its modules and
-- procedural languages, LLVM JIT included; `docs` the HTML manual.
-- Upstream's regression and TAP tests (check-world; --enable-tap-tests with
-- Perl's IPC::Run) run as Arch Linux runs them.

local major = version:match("^(%d+)")

metadata({
	name = "postgresql",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Sophisticated object-relational DBMS",
	website = "https://www.postgresql.org/",
	git = "https://git.postgresql.org/gitweb/?p=postgresql.git",
	license = "PostgreSQL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The PostgreSQL Global Development Group",
		website = "https://www.postgresql.org/",
	},
	sub_packages = { "main", "libs", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"initdb",
			"oid2name",
			"pg_amcheck",
			"pg_archivecleanup",
			"pg_basebackup",
			"pg_checksums",
			"pg_combinebackup",
			"pg_controldata",
			"pg_createsubscriber",
			"pg_ctl",
			"pg_receivewal",
			"pg_recvlogical",
			"pg_resetwal",
			"pg_rewind",
			"pg_test_fsync",
			"pg_test_timing",
			"pg_upgrade",
			"pg_waldump",
			"pg_walsummary",
			"pgbench",
			"postgres",
			"postgresql-check-db-dir",
		},
		libs = {
			"clusterdb",
			"createdb",
			"createuser",
			"dropdb",
			"dropuser",
			"ecpg",
			"pg_config",
			"pg_dump",
			"pg_dumpall",
			"pg_isready",
			"pg_restore",
			"psql",
			"reindexdb",
			"vacuumdb",
			"vacuumlo",
		},
		docs = {},
	},
	sub_provides = {
		main = {},
		libs = { "libecpg.so", "libecpg_compat.so", "libpgtypes.so", "libpq.so" },
		docs = {},
	},
	backup = {
		"${usrroot}/etc/logrotate.d/postgresql",
		"${usrroot}/etc/pam.d/postgresql",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			commands = { "postgres" },
			hints = { dnf = "postgresql-server", pacman = "postgresql" },
		},
		libs = {
			libs = { "libpq.so.5" },
			hints = { dnf = "libpq", pacman = "postgresql-libs" },
		},
	},
	tags = { "c", "database", "sql", "daemon", "library" },
	sources = {
		{
			url = "https://ftp.postgresql.org/pub/source/v" .. version .. "/postgresql-" .. version .. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bison",
					"zoi:@core/curl",
					"zoi:@core/docbook-xml",
					"zoi:@core/docbook-xsl",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/icu",
					"zoi:@core/krb5",
					"zoi:@core/liburing",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/llvm",
					"zoi:@core/llvm:clang",
					"zoi:@core/lz4",
					"zoi:@core/make",
					"zoi:@core/numactl",
					"zoi:@core/openldap:libs",
					"zoi:@core/openssl",
					"zoi:@core/pam",
					"zoi:@core/patch",
					"zoi:@core/perl",
					-- the TAP tests (configure checks for it)
					"zoi:@core/perl/ipc-run",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/readline",
					"zoi:@core/systemd",
					"zoi:@core/tcl",
					"zoi:@core/tzdata",
					"zoi:@core/util-linux",
					"zoi:@core/util-linux:libs",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/icu",
					"zoi:@core/krb5",
					"zoi:@core/liburing",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/llvm:libs",
					"zoi:@core/lz4",
					"zoi:@core/numactl",
					"zoi:@core/openldap:libs",
					"zoi:@core/openssl",
					"zoi:@core/pam",
					"zoi:@core/postgresql:libs",
					"zoi:@core/systemd:libs",
					"zoi:@core/tzdata",
					"zoi:@core/util-linux:libs",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
				optional = {
					"zoi:@core/logrotate:rotates the server log",
					"zoi:@core/perl:for PL/Perl",
					"zoi:@core/python:for PL/Python 3",
					"zoi:@core/tcl:for PL/Tcl",
				},
			},
			libs = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/glibc",
					"zoi:@core/krb5",
					"zoi:@core/lz4",
					"zoi:@core/openldap:libs",
					"zoi:@core/openssl",
					"zoi:@core/readline",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
})

local src = "postgresql-" .. version

-- The client side, Arch Linux's postgresql-libs (its _pick lists), as
-- paths of the staged root.
local libs_files = {
	"usr/bin/pg_config",
	"usr/bin/pg_dump",
	"usr/bin/pg_dumpall",
	"usr/bin/pg_isready",
	"usr/bin/pg_restore",
	"usr/bin/clusterdb",
	"usr/bin/reindexdb",
	"usr/bin/vacuumdb",
	"usr/bin/createdb",
	"usr/bin/dropdb",
	"usr/bin/createuser",
	"usr/bin/dropuser",
	"usr/bin/ecpg",
	"usr/bin/psql",
	"usr/bin/vacuumlo",
	"usr/include/ecpg*",
	"usr/include/libpq*",
	"usr/include/pg*",
	"usr/include/postgres_*",
	"usr/include/sql*",
	"usr/include/postgresql/internal",
	"usr/lib/lib*",
	"usr/lib/pkgconfig",
	"usr/share/locale/*/LC_MESSAGES/ecpg*",
	"usr/share/locale/*/LC_MESSAGES/libpq*",
	"usr/share/locale/*/LC_MESSAGES/pgscripts*",
	"usr/share/locale/*/LC_MESSAGES/psql*",
	"usr/share/locale/*/LC_MESSAGES/pg_config-*",
	"usr/share/locale/*/LC_MESSAGES/pg_dump-*",
	"usr/share/man/man1/pg_config.1",
	"usr/share/man/man1/pg_dump.1",
	"usr/share/man/man1/pg_dumpall.1",
	"usr/share/man/man1/pg_isready.1",
	"usr/share/man/man1/pg_restore.1",
	"usr/share/man/man1/clusterdb.1",
	"usr/share/man/man1/reindexdb.1",
	"usr/share/man/man1/vacuumdb.1",
	"usr/share/man/man1/createdb.1",
	"usr/share/man/man1/dropdb.1",
	"usr/share/man/man1/createuser.1",
	"usr/share/man/man1/dropuser.1",
	"usr/share/man/man1/ecpg.1",
	"usr/share/man/man1/psql.1",
	"usr/share/man/man1/vacuumlo.1",
	"usr/share/postgresql/pg_service.conf.sample",
	"usr/share/postgresql/psqlrc.sample",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/0001-Set-DEFAULT_PGSOCKET_DIR-to-run-postgresql.patch"
			patch -Np1 -i "$PKGLUADIR/patches/0002-Force-RPATH-to-be-used-for-the-PL-Perl-plugin.patch"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	-- Arch Linux's options. Built once (the
	-- server, contrib and the documentation: `make world`), for the three
	-- sub-packages' runs.
	once.run("built", function()
		sh.run(
			[[
			# Fat LTO objects for the static libraries, as Arch Linux.
			case " ${CFLAGS:-} " in
				*" -flto"*)
					export CFLAGS="$CFLAGS -ffat-lto-objects"
					export CXXFLAGS="${CXXFLAGS:-} -ffat-lto-objects"
					;;
			esac
			# prove, for the TAP tests.
			export PATH="$PATH:/usr/bin/core_perl"
			mkdir -p build
			cd build
			"../$SRC/configure" \
				--prefix=/usr \
				--sysconfdir=/etc \
				--mandir=/usr/share/man \
				--datadir=/usr/share/postgresql \
				--disable-rpath \
				--enable-nls \
				--enable-tap-tests \
				--with-gssapi \
				--with-icu \
				--with-ldap \
				--with-libcurl \
				--with-libnuma \
				--with-liburing \
				--with-libxml \
				--with-libxslt \
				--with-llvm \
				--with-lz4 \
				--with-openssl \
				--with-pam \
				--with-perl \
				--with-python \
				--with-readline \
				--with-system-tzdata=/usr/share/zoneinfo \
				--with-systemd \
				--with-tcl \
				--with-uuid=e2fs \
				--with-zstd
			make -j"$(nproc)" world
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[make -C build DESTDIR="$ROOT" install-world]])
	if sub == "main" then
		files.remove(libs_files)
		files.remove({ "usr/share/doc" })
		sh.run(
			[[
			sed -e "s/%PGMAJORVERSION%/$MAJOR/g" \
				-e "s/%PREVMAJORVERSION%/$((MAJOR - 1))/g" \
				"$PKGLUADIR/files/postgresql-check-db-dir.in" > "$ROOT/usr/bin/postgresql-check-db-dir"
			chmod 755 "$ROOT/usr/bin/postgresql-check-db-dir"
			install -Dm644 "$PKGLUADIR/files/postgresql.pam" "$ROOT/etc/pam.d/postgresql"
			install -Dm644 "$PKGLUADIR/files/postgresql.logrotate" "$ROOT/etc/logrotate.d/postgresql"
			install -Dm644 "$PKGLUADIR/files/postgresql.service" -t "$ROOT/usr/lib/systemd/system"
			install -Dm644 "$PKGLUADIR/files/postgresql.sysusers" "$ROOT/usr/lib/sysusers.d/postgresql.conf"
			install -Dm644 "$PKGLUADIR/files/postgresql.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/postgresql.conf"
		]],
			{ MAJOR = major }
		)
	elseif sub == "libs" then
		files.keep(libs_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/doc" })
	end

	zlicense(src .. "/COPYRIGHT")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "libs" then
		-- The staged client programs and libpq, against the staged
		-- libraries.
		sh.run(
			[[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/psql" --version | grep -qF "$VER"
			"$ROOT/usr/bin/pg_config" --version | grep -qF "$VER"
			test -f "$ROOT/usr/lib/pkgconfig/libpq.pc"
			test -f "$ROOT/usr/include/libpq-fe.h"
			w="$(mktemp -d "$PWD/libpq-test.XXXXXX")"
			cd "$w"
			printf '#include <stdio.h>\n#include <libpq-fe.h>\nint main(void) { printf("%%d\\n", PQlibVersion()); return 0; }\n' > t.c
			gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lpq
			test "$(./t)" -ge "$((MAJOR * 10000))"
			cd - >/dev/null
			rm -rf "$w"
		]],
			{ VER = version, MAJOR = major }
		)
	elseif sub == "docs" then
		sh.run([[test -f "$ROOT/usr/share/doc/postgresql/html/index.html"]])
	else
		-- Upstream's regression tests of the server, contrib and the
		-- procedural languages, and the TAP tests of the programs, as Arch
		-- Linux runs them (check-world). The server refuses to run as root,
		-- so they only run in an unprivileged build. Then the staged server.
		sh.run(
			[[
			export LANG=C LC_ALL=C
			if [ "$(id -u)" != 0 ]; then
				# In parallel (each suite runs its own temporary server), as
				# the TAP tests make it the longest step.
				if ! make -C build -j"$(nproc)" check-world; then
					find build -name regression.diffs -exec cat -- {} +
					find build -path '*/tmp_check/log/regress_log_*' -exec tail -n 50 -- {} +
					exit 1
				fi
			else
				echo "Building as root: PostgreSQL's regression tests cannot run." >&2
			fi
			export LD_LIBRARY_PATH="$PWD/build/src/interfaces/libpq"
			"$ROOT/usr/bin/postgres" --version | grep -qF "$VER"
			test -f "$ROOT/usr/lib/postgresql/llvmjit.so"
			test -f "$ROOT/usr/lib/postgresql/plpython3.so"
			test -x "$ROOT/usr/bin/postgresql-check-db-dir"
			grep -qx "PGMAJORVERSION=$MAJOR" "$ROOT/usr/bin/postgresql-check-db-dir"
			test ! -e "$ROOT/usr/bin/psql"
		]],
			{ VER = version, MAJOR = major }
		)
	end
	return true
end
