local version = ZOI.VERSION or "2.7.2"
local once = REQUIRE("once")
-- sha512 computed from the downloaded release (verified against the
-- signature below); its sha256 matches Arch's openldap 2.7.2 .SRCINFO.
local sha512 = "3653a97a9fb987d2015a9c9316a86a24fcc1e8f455b752e69790e4d692daaab330cf361fc1869cf089d3de6a42e0f381658cea5bea110b54841f751b04551821"
-- Release signing key (OpenLDAP Project), from upstream's published key
-- (https://www.openldap.org/software/download/OpenLDAP/gpg-pubkey.txt);
-- matches Arch's validpgpkeys.
local signing_key = "3CE269B5398BC8B785645E987F67D5FD1CE1CBCE"

-- Arch splits this into `libldap` (client libraries) and `openldap` (server
-- and tools). Here `libs` is the client library sub-package that other
-- packages depend on (`zoi:@core/openldap:libs`: audit, cyrus-sasl, gnupg,
-- krb5, nfs-utils, quota-tools, sudo); `main` is slapd + tools (nfs-utils).
metadata({
	name = "openldap",
	repo = "core",
	version = version,
	revision = "4",
	debug = { sub_package = true },
	description = "Lightweight Directory Access Protocol (LDAP) client and server",
	website = "https://www.openldap.org/",
	license = "OLDAP-2.8",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The OpenLDAP Foundation",
		website = "https://www.openldap.org/",
	},
	bins = {
		"ldapadd",
		"ldapcompare",
		"ldapdelete",
		"ldapexop",
		"ldapmodify",
		"ldapmodrdn",
		"ldappasswd",
		"ldapsearch",
		"ldapurl",
		"ldapvc",
		"ldapwhoami",
		"slapacl",
		"slapadd",
		"slapauth",
		"slapcat",
		"slapd",
		"slapdn",
		"slapindex",
		"slapmodify",
		"slappasswd",
		"slapschema",
		"slaptest",
	},
	-- Binaries of sub-packages other than the ones above.
	sub_bins = {
		libs = {},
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
			commands = { "slapd" },
			hints = { dnf = "openldap-servers", pacman = "openldap" },
		},
		libs = {
			libs = { "liblber.so.2", "libldap.so.2" },
			hints = { dnf = "openldap" },
		},
	},
	sub_packages = { "main", "libs" },
	main_subs = { "main" },
	backup = {
		"${usrroot}/etc/openldap/ldap.conf",
		"${usrroot}/etc/openldap/slapd.conf",
		"${usrroot}/etc/openldap/slapd.ldif",
	},
	tags = { "c", "library", "daemon", "ldap" },
	sources = {
		{
			url = "https://www.openldap.org/software/download/OpenLDAP/openldap-release/openldap-" .. version .. ".tgz",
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
					"zoi:@core/gcc",
					"zoi:@core/cyrus-sasl:libs",
					-- Argon2 password hashing (the argon2 module).
					"zoi:@core/libsodium",
					"zoi:@core/libtool",
					"zoi:@core/libxcrypt",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/perl",
					"zoi:@core/systemd",
					"zoi:@core/tar",
					"zoi:@core/util-linux",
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
					"zoi:@core/glibc",
					"zoi:@core/libsodium",
					"zoi:@core/libtool",
					"zoi:@core/libxcrypt",
					"zoi:@core/openldap:libs",
					"zoi:@core/openssl",
					"zoi:@core/perl",
					"zoi:@core/systemd:libs",
					"zoi:@core/util-linux:libs",
				},
			},
			libs = {
				required = {
					"zoi:@core/cyrus-sasl:libs",
					"zoi:@core/glibc",
					"zoi:@core/openssl",
				},
			},
		},
	},
})

service({
	units = {
		systemd = { "slapd.service" },
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

-- Extra modules from contrib/slapd-modules, as built by Arch.
local extra_modules = "nssov autogroup lastbind lastmod passwd/sha2 passwd/pbkdf2 passwd/totp allowed noopsrch"
opts.env.EXTRA_MODULES = extra_modules

function prepare()
	-- Once: every sub-package's run calls prepare(), and the slapd.service
	-- edit below would add its -u/-g options again.
	once.run("prepared", function()
		cmd(
			[[
			cd "openldap-$VER"

			# Rocky Linux 10's fix for ITS#9952 (not in 2.7.2): libldap's
			# destructor no longer frees the OpenSSL context, which crashed
			# programs that call OPENSSL_cleanup() before exiting.
			patch -Np1 -i "$PKGLUADIR/patches/0001-libldap-avoid-SSL-context-cleanup-during-library-destruction.patch"

			# Change library permissions from 0644 to 0755
			sed -i 's|-m 644 $(LIBRARY)|-m 755 $(LIBRARY)|' libraries/liblber/Makefile.in libraries/libldap/Makefile.in

			# Change the rundir to /run/openldap
			sed -i 's|#define LDAPI_SOCK LDAP_RUNDIR LDAP_DIRSEP "run" LDAP_DIRSEP "ldapi"|#define LDAPI_SOCK LDAP_DIRSEP "run" LDAP_DIRSEP "openldap" LDAP_DIRSEP "ldapi"|' include/ldap_defaults.h
			sed -i 's|%LOCALSTATEDIR%/run|/run/openldap|' servers/slapd/slapd.conf servers/slapd/slapd.ldif
			sed -i 's|-$(MKDIR) $(DESTDIR)$(localstatedir)/run|-$(MKDIR) $(DESTDIR)/run/openldap|' servers/slapd/Makefile.in

			# Adapt the upstream systemd service
			sed -i -e "s|EnvironmentFile.*|EnvironmentFile=-/etc/conf.d/slapd|" -e "s/slapd -d 0/\0 -u ldap -g ldap/" servers/slapd/slapd.service
		]],
			opts
		)
	end)
end

function build()
	-- As Arch: Argon2 password hashing through libsodium, WiredTiger
	-- disabled. (2.7 removed the SQL backend, so unixODBC is not needed.)
	-- Built once, for both sub-packages' runs.
	once.run("built", function()
		cmd(
			[[
			cd "openldap-$VER"
			./configure \
				--prefix=/usr \
				--libexecdir=/usr/lib \
				--sysconfdir=/etc \
				--localstatedir=/var/lib/openldap \
				--sbindir=/usr/bin \
				--enable-dynamic \
				--enable-syslog \
				--enable-ipv6 \
				--enable-local \
				--enable-crypt \
				--enable-spasswd \
				--enable-modules \
				--enable-backends \
				--disable-wt \
				--enable-argon2 \
				--with-argon2=libsodium \
				--enable-overlays=mod \
				--with-cyrus-sasl \
				--with-systemd \
				--with-tls=openssl \
				--with-threads

			sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool

			make

			for module in $EXTRA_MODULES; do
				make -C "contrib/slapd-modules/$module" \
					OPT="${CFLAGS:--O2 -pipe} ${CPPFLAGS:-}" \
					prefix=/usr \
					libexecdir=/usr/lib \
					sysconfdir=/etc/openldap
			done
		]],
			opts
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "main" or sub == "" then
		cmd(
			[[
			cd "openldap-$VER"
			for dir in clients servers doc/man/man1 doc/man/man5 doc/man/man8; do
				make -C "$dir" DESTDIR="$ROOT" install STRIP_OPTS=
			done

			for module in $EXTRA_MODULES; do
				make -C "contrib/slapd-modules/$module" \
					prefix=/usr \
					libexecdir=/usr/lib \
					sysconfdir=/etc/openldap \
					DESTDIR="$ROOT" install
				# passwd/* have no man page
				name="$(basename "$module")"
				if [ -f "contrib/slapd-modules/$module/slapo-$name.5" ]; then
					install -m644 -t "$ROOT/usr/share/man/man5" "contrib/slapd-modules/$module/slapo-$name.5"
				fi
			done

			# Belongs to the libs sub-package
			rm "$ROOT/usr/share/man/man5/ldap.conf.5"

			# systemd-tmpfiles creates this directory
			rm -r "$ROOT/run"

			# Duplicate configuration files
			rm "$ROOT"/etc/openldap/*.default

			# Libtool archives of the modules are not needed
			find "$ROOT/usr/lib" -name '*.la' -delete

			ln -s ../lib/slapd "$ROOT/usr/bin/slapd"

			# Ownership root:ldap is applied by the tmpfiles rules (the ldap
			# group only exists on the target system).
			chmod 640 "$ROOT/etc/openldap/slapd.conf" "$ROOT/etc/openldap/slapd.ldif"

			install -Dm644 "$PKGLUADIR/files/openldap.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/openldap.conf"
			install -Dm644 "$PKGLUADIR/files/openldap.sysusers" "$ROOT/usr/lib/sysusers.d/openldap.conf"
		]],
			opts
		)
	elseif sub == "libs" then
		cmd(
			[[
			cd "openldap-$VER"
			for dir in include libraries doc/man/man3; do
				make -C "$dir" DESTDIR="$ROOT" install
			done
			install -Dm644 -t "$ROOT/usr/share/man/man5" doc/man/man5/ldap.conf.5

			# Duplicate configuration files
			rm "$ROOT"/etc/openldap/*.default

			find "$ROOT/usr/lib" -name '*.la' -delete
		]],
			opts
		)
	end

	zlicense("openldap-" .. version .. "/LICENSE")
	zlicense("openldap-" .. version .. "/COPYRIGHT")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "libs" then
		cmd(
			[[
			test -e "$ROOT/usr/lib/libldap.so.2"
			test -e "$ROOT/usr/lib/liblber.so.2"
			test -f "$ROOT/usr/include/ldap.h"
			test -f "$ROOT/usr/lib/pkgconfig/ldap.pc"
			test -f "$ROOT/etc/openldap/ldap.conf"
			nm -D --defined-only "$ROOT/usr/lib/libldap.so.2" | grep -qw ldap_initialize
		]],
			opts
		)
	else
		-- Upstream's test suite, as Arch Linux's check() runs it (slapd with
		-- the mdb backend, over local sockets). Then the staged files;
		-- libldap and liblber are the libs sub-package, so they come from
		-- the build tree. -VV prints the version (to stderr) and exits.
		cmd(
			[[
			make -C "openldap-$VER" test
			# The unit runs slapd as ldap:ldap, the options added once.
			test "$(grep -o -- '-u ldap -g ldap' "$ROOT/usr/lib/systemd/system/slapd.service" | wc -l)" = 1
			test -x "$ROOT/usr/lib/slapd"
			test -e "$ROOT/usr/bin/slapd"
			test -f "$ROOT/etc/openldap/slapd.conf"
			# The Argon2 password module, linked to libsodium.
			readelf -d "$ROOT"/usr/lib/openldap/argon2.so | grep -q 'libsodium'
			libs="$PWD/openldap-$VER/libraries"
			if LD_LIBRARY_PATH="$libs/libldap/.libs:$libs/liblber/.libs" \
				"$ROOT/usr/bin/ldapsearch" -VV 2>ldapsearch-version.txt; then :; fi
			grep -qF "$VER" ldapsearch-version.txt
			rm ldapsearch-version.txt
		]],
			opts
		)
	end
	return true
end
