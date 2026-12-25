local version = ZOI.VERSION or "2.1.28"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"db15af9079758a9f385457a79390c8a7cd7ea666573dace8bf4fb01bb4b49037538d67285727d6a70ad799d2e2318f265c9372e2427de9371d626a1959dd6f78"
-- Release signing key (Quanah Gibson-Mount), matches Arch's validpgpkeys.
local signing_key = "DEA1999F0CDB1AAEBA001E0DBEE3E3B4D2F06546"

-- Like Arch (libsasl + cyrus-sasl{,-gssapi,-ldap,-sql}), the library and the
-- self-contained mechanisms live in `libs`, so that openldap's client
-- library can use SASL without pulling in krb5/openldap themselves. `main`
-- carries saslauthd and the GSSAPI, LDAPDB and SQL (MySQL/MariaDB,
-- PostgreSQL and SQLite, as Arch) plugins. The SQL plugin's client
-- libraries close a build cycle (postgresql and krb5 link openldap's
-- library, which uses cyrus-sasl:libs, as it already did for krb5 and
-- openldap here): they are published, so CI builds this with them.
-- Built as Arch Linux builds it, with the upstream fixes it cherry-picks
-- (patches/) and upstream's checks. Rocky Linux's many patches are Red
-- Hat's own (channel binding, its test infrastructure, FIPS) or upstream
-- fixes Arch already picks.
metadata({
	name = "cyrus-sasl",
	repo = "core",
	version = version,
	revision = "4",
	debug = { sub_package = true },
	description = "Cyrus Simple Authentication Service Layer (SASL) library",
	website = "https://www.cyrusimap.org/sasl/",
	license = "BSD-3-Clause-Attribution",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Carnegie Mellon University and the Cyrus project",
		website = "https://github.com/cyrusimap/cyrus-sasl",
	},
	bins = { "saslauthd", "testsaslauthd" },
	-- Binaries of sub-packages other than the ones above.
	sub_bins = {
		libs = { "pluginviewer", "sasldblistusers2", "saslpasswd2" },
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
			commands = { "saslauthd" },
			hints = { dnf = "cyrus-sasl", pacman = "cyrus-sasl" },
		},
		libs = {
			libs = { "libsasl2.so.3" },
			hints = { dnf = "cyrus-sasl-lib" },
		},
	},
	sub_packages = { "main", "libs" },
	main_subs = { "main" },
	backup = {
		"${usrroot}/etc/conf.d/saslauthd",
	},
	tags = { "c", "library", "authentication" },
	sources = {
		{
			url = "https://github.com/cyrusimap/cyrus-sasl/releases/download/cyrus-sasl-" .. version .. "/cyrus-sasl-" .. version .. ".tar.gz",
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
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
					"zoi:@core/gdbm",
					"zoi:@core/krb5",
					"zoi:@core/openldap:libs",
					"zoi:@core/libtool",
					"zoi:@core/libxcrypt",
					"zoi:@core/make",
					-- The SQL plugin's MySQL/MariaDB support.
					"zoi:@core/mariadb-connector-c",
					"zoi:@core/openssl",
					"zoi:@core/pam",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					-- The SQL plugin's PostgreSQL support (libpq).
					"zoi:@core/postgresql:libs",
					"zoi:@core/sqlite",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		sub_packages = {
			main = {
				required = {
					"zoi:@core/cyrus-sasl:libs",
					"zoi:@core/gdbm",
					"zoi:@core/glibc",
					"zoi:@core/krb5",
					"zoi:@core/libxcrypt",
					"zoi:@core/mariadb-connector-c",
					"zoi:@core/openldap:libs",
					"zoi:@core/openssl",
					"zoi:@core/pam",
					"zoi:@core/postgresql:libs",
					"zoi:@core/sqlite",
				},
			},
			libs = {
				required = {
					"zoi:@core/gdbm",
					"zoi:@core/glibc",
					"zoi:@core/openssl",
				},
			},
		},
	},
})

service({
	units = {
		systemd = { "saslauthd.service" },
	},
})

local src = "cyrus-sasl-" .. version

function prepare()
	-- Upstream fixes Arch cherry-picks onto 2.1.28 (the CVE-2022-24407 fix
	-- Arch also picks is already in the release tarball). 0001 and 0007
	-- change configure.ac, so the build system is regenerated.
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			for p in "$PKGLUADIR"/patches/0*.patch; do
				patch -Np1 -i "$p"
			done
			autoreconf -fiv
		]],
			{ SRC = src }
		)
	end)
end

function build()
	-- Arch Linux's options: every mechanism but the obsolete or unsafe ones
	-- (KERBEROS_V4, OTP, PASSDSS, SRP), gdbm for sasldb, PAM, LDAP and
	-- SQLite for saslauthd and the auxprop plugins.
	once.run("built", function()
		autotools.configure(src, {
			"--disable-krb4",
			"--disable-macos-framework",
			"--disable-otp",
			"--disable-passdss",
			"--disable-srp",
			"--disable-srp-setpass",
			"--disable-static",
			"--enable-alwaystrue",
			"--enable-anon",
			"--enable-auth-sasldb",
			"--enable-checkapop",
			"--enable-cram",
			"--enable-digest",
			"--enable-gssapi",
			"--enable-ldapdb",
			"--enable-login",
			"--enable-ntlm",
			"--enable-plain",
			"--enable-shared",
			"--enable-sql",
			"--infodir=/usr/share/info",
			"--mandir=/usr/share/man",
			"--sbindir=/usr/bin",
			"--sysconfdir=/etc",
			"--with-dblib=gdbm",
			"--with-devrandom=/dev/urandom",
			"--with-configdir=/etc/sasl2:/etc/sasl:/usr/lib/sasl2",
			"--with-ldap",
			"--with-mysql=/usr",
			"--with-pam",
			"--with-pgsql=/usr/lib",
			"--with-saslauthd=/run/saslauthd",
			"--with-sqlite3=/usr/lib",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "main" then
		sh.run(
			[[
			cd "$SRC"
			make DESTDIR="$ROOT" install -C saslauthd
			make DESTDIR="$ROOT" install-data-local -C saslauthd

			install -vdm755 "$ROOT/usr/lib/sasl2"
			cp -av plugins/.libs/libgs2.so* plugins/.libs/libgssapiv2.so* \
				plugins/.libs/libldapdb.so* plugins/.libs/libsql.so* "$ROOT/usr/lib/sasl2/"

			install -vDm644 "$PKGLUADIR/files/saslauthd.conf.d" "$ROOT/etc/conf.d/saslauthd"
			install -vDm644 "$PKGLUADIR/files/saslauthd.service" -t "$ROOT/usr/lib/systemd/system/"
		]],
			{ SRC = src }
		)
	elseif sub == "libs" then
		sh.run(
			[[
			cd "$SRC"
			make DESTDIR="$ROOT" install-pkgconfigDATA
			for target in include lib sasldb plugins utils; do
				make DESTDIR="$ROOT" install -C "$target"
			done
			# These plugins belong to the main sub-package.
			rm -fv "$ROOT"/usr/lib/sasl2/libgs2.so* "$ROOT"/usr/lib/sasl2/libgssapiv2.so* \
				"$ROOT"/usr/lib/sasl2/libldapdb.so* "$ROOT"/usr/lib/sasl2/libsql.so*
			# Libtool archives are not shipped (as with Arch's !libtool).
			find "$ROOT/usr/lib" -name '*.la' -delete
		]],
			{ SRC = src }
		)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "libs" then
		-- Upstream's checks, as Arch Linux and Rocky Linux run them; then
		-- the staged saslpasswd2 stores a user in a sasldb file and
		-- sasldblistusers2 reads it back, with the staged plugins.
		sh.run([[make -C "$SRC" -k check]], { SRC = src })
		sh.run([[
			export LD_LIBRARY_PATH="$ROOT/usr/lib" SASL_PATH="$ROOT/usr/lib/sasl2"
			test -f "$ROOT/usr/include/sasl/sasl.h"
			test -f "$ROOT/usr/lib/pkgconfig/libsasl2.pc"
			test -e "$ROOT/usr/lib/sasl2/libplain.so"
			nm -D --defined-only "$ROOT/usr/lib/libsasl2.so.3" | grep -qw sasl_client_init
			w="$(mktemp -d "$PWD/sasl-test.XXXXXX")"
			printf 'secret' | "$ROOT/usr/bin/saslpasswd2" -p -c -f "$w/sasldb" -u zoi.test alice
			"$ROOT/usr/bin/sasldblistusers2" -f "$w/sasldb" | grep -q '^alice@zoi.test: userPassword'
			rm -rf "$w"
		]])
	else
		sh.run([[
			test -x "$ROOT/usr/bin/saslauthd"
			test -x "$ROOT/usr/bin/testsaslauthd"
			test -e "$ROOT/usr/lib/sasl2/libgssapiv2.so"
			test -e "$ROOT/usr/lib/sasl2/libsql.so"
			# The SQL plugin with all three back ends.
			sql="$(readelf -d "$ROOT/usr/lib/sasl2/libsql.so")"
			for l in 'libmariadb\|libmysqlclient' libpq libsqlite3; do
				printf '%s\n' "$sql" | grep -q "$l" || { echo "libsql.so without $l" >&2; exit 1; }
			done
			test -f "$ROOT/usr/lib/systemd/system/saslauthd.service"
			"$ROOT/usr/bin/saslauthd" -v 2>&1 | grep -F "$VER"
		]], { VER = version })
	end
	return true
end
