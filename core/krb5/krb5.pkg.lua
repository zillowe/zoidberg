local version = ZOI.VERSION or "1.22.5"
local sh = REQUIRE("sh")
local sha512 =
	"dd49c36e06e1df8cfc1ddc81f37c46488c26370cffc8e0468d40736da8a87bc464449826233d53acd8f5c7c7d72d2541235f2d888f17a7dbd92ac362397c7691"
-- Upstream signs releases (key C4493CB739F4A89F9852CBC20CBA08575F8372DF,
-- Greg Hudson, listed in Arch's validpgpkeys; it is the issuer of the
-- 1.22.4 .asc), but the key is only bound with SHA-1 self-signatures, which
-- Zoi's verifier rejects. The hash matches the one Gentoo records for the
-- same tarball (app-crypt/mit-krb5 Manifest); the pinned hash is the trust
-- anchor.

-- As Arch Linux builds it, now with the system libverto as Arch does
-- (libverto is packaged). Rocky Linux ships 1.21.3 with backports; every
-- 2026 CVE fix it carries is in 1.22.4.

metadata({
	name = "krb5",
	repo = "core",
	version = version,
	revision = "1",
	-- No link-time optimisation: upstream's ASN.1 encoding test crashes
	-- with it.
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	debug = { sub_package = true },
	description = "The Kerberos network authentication system",
	website = "https://web.mit.edu/kerberos/",
	license = "MIT AND BSD-2-Clause AND BSD-3-Clause AND ISC AND OLDAP-2.8",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Massachusetts Institute of Technology",
		website = "https://web.mit.edu/kerberos/",
	},
	bins = {
		"gss-client",
		"gss-server",
		"k5srvutil",
		"kadmin",
		"kadmin.local",
		"kadmind",
		"kdb5_ldap_util",
		"kdb5_util",
		"kdestroy",
		"kinit",
		"klist",
		"kpasswd",
		"kprop",
		"kpropd",
		"kproplog",
		"krb5-config",
		"krb5kdc",
		"ksu",
		"kswitch",
		"ktutil",
		"kvno",
		"sclient",
		"sim_client",
		"sim_server",
		"sserver",
		"uuclient",
		"uuserver",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = {
			"libgssapi_krb5.so.2",
			"libgssrpc.so.4",
			"libk5crypto.so.3",
			"libkadm5clnt_mit.so.12",
			"libkadm5srv_mit.so.12",
			"libkdb5.so.10",
			"libkdb_ldap.so.1",
			"libkrad.so.0",
			"libkrb5.so.3",
			"libkrb5support.so.0",
		},
		hints = { dnf = "krb5-libs libkadm5 krb5-server-ldap", pacman = "krb5" },
	},
	backup = {
		"${usrroot}/etc/krb5.conf",
		"${usrroot}/var/lib/krb5kdc/kdc.conf",
	},
	tags = { "c", "library", "authentication", "kerberos" },
	sources = {
		{
			url = {
				"https://kerberos.org/dist/krb5/" .. (version:match("^(%d+%.%d+)")) .. "/krb5-" .. version .. ".tar.gz",
				"https://web.mit.edu/kerberos/dist/krb5/" .. (version:match("^(%d+%.%d+)")) .. "/krb5-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/e2fsprogs",
					"zoi:@core/gcc",
					"zoi:@core/keyutils",
					"zoi:@core/openldap:libs",
					"zoi:@core/libverto",
					"zoi:@core/lmdb",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/e2fsprogs",
			"zoi:@core/glibc",
			"zoi:@core/keyutils",
			-- Arch Linux's libverto-module-base: libverto with its
			-- libevent module.
			"zoi:@core/libverto",
			"zoi:@core/lmdb",
			"zoi:@core/openldap:libs",
			"zoi:@core/openssl",
		},
	},
})

-- The KDC. The administration server (krb5-kadmind.service) runs on the
-- primary KDC only, krb5-kpropd on replicas.
service({
	units = {
		systemd = { "krb5-kdc.service" },
	},
})

local src = "krb5-" .. version

function prepare()
	-- As Arch Linux (FS#25384). The OpenSSL 4 fixes Arch carried on 1.22.2
	-- are part of 1.22.3.
	sh.run([[sed -i "/KRB5ROOT=/s/\/local//" "$SRC/src/util/ac_check_krb5.m4"]], { SRC = src })
end

function build()
	-- Arch Linux's options and flags, plus keyutils (KEYRING credential
	-- caches; Arch gets it by detection).
	sh.run(
		[[
		cd "$SRC/src"
		export CFLAGS="${CFLAGS:--O2 -pipe} -fPIC -fno-strict-aliasing -fstack-protector-all -std=gnu17"
		export WARN_CFLAGS=""
		# By its file name: the build environment also has an older krb5, whose
		# own libverto.so.0 takes the place of libverto.so there.
		export VERTO_LIBS=/usr/lib/libverto.so.1
		./configure \
			--prefix=/usr \
			--sbindir=/usr/bin \
			--sysconfdir=/etc \
			--localstatedir=/var/lib \
			--enable-shared \
			--with-system-et \
			--with-system-ss \
			--disable-rpath \
			--without-tcl \
			--enable-dns-for-realm \
			--with-keyutils \
			--with-ldap \
			--with-lmdb \
			--with-system-verto
		make -j"$(nproc)"
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		cd "$SRC/src"
		make DESTDIR="$ROOT" EXAMPLEDIR=/usr/share/doc/krb5/examples install

		# Fix FS#29889
		install -m644 plugins/kdb/ldap/libkdb_ldap/kerberos.ldif plugins/kdb/ldap/libkdb_ldap/kerberos.schema \
			"$ROOT/usr/share/doc/krb5/examples"

		install -Dpm644 config-files/krb5.conf -t "$ROOT/etc"
		install -Dpm644 config-files/kdc.conf -t "$ROOT/var/lib/krb5kdc"

		install -Dm644 util/ac_check_krb5.m4 -t "$ROOT/usr/share/aclocal"

		# systemd units (from Arch Linux)
		install -Dm644 "$PKGLUADIR"/files/krb5-kadmind.service "$PKGLUADIR"/files/krb5-kdc.service \
			"$PKGLUADIR"/files/krb5-kpropd.service "$PKGLUADIR"/files/krb5-kpropd@.service \
			"$PKGLUADIR"/files/krb5-kpropd.socket -t "$ROOT/usr/lib/systemd/system"

		# Empty directories (Arch: !emptydirs)
		find "$ROOT" -depth -type d -empty -delete

		# As Fedora, drop-ins, for the system-wide policy among others: its
		# link belongs to core/crypto-policies, since Kerberos fails on a
		# link to nothing. At the end, as the first value of a setting
		# counts: what is written above it wins.
		printf '\nincludedir /etc/krb5.conf.d/\n' >> "$ROOT/etc/krb5.conf"
		install -d "$ROOT/etc/krb5.conf.d"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/NOTICE")
end

function test()
	-- Arch Linux runs no tests. Upstream's crypto and ASN.1 encoder tests
	-- run here (the rest of `make check` starts daemons and uses kernel
	-- keyrings, which build containers may block). Then a whole realm with
	-- the staged programs: a database and a principal made with kdb5_util
	-- and kadmin.local, a KDC on the loopback interface, and kinit getting
	-- a ticket from it.
	sh.run(
		[[
		make -C "$SRC/src/lib/crypto" check
		make -C "$SRC/src/tests/asn.1" check
	]],
		{ SRC = src }
	)
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		B="$ROOT/usr/bin"
		"$B/krb5-config" --version | grep -qF "$VER"
		test -d "$ROOT/etc/krb5.conf.d"
		# The KDC links @core/libverto, not the libverto.so.0 an older krb5
		# in the build environment brings along, as 1.22.4-2 did: it did not
		# start on a system without that one.
		if ls "$ROOT"/usr/lib/libverto*; then exit 1; fi
		readelf -d "$B/krb5kdc" | grep -qF '[libverto.so.1]'
		if grep -rlF libverto.so.0 "$B" "$ROOT/usr/lib"; then exit 1; fi
		if ldd "$B/krb5kdc" | grep 'not found'; then exit 1; fi
		w="$(mktemp -d "$PWD/krb5-test.XXXXXX")"
		port=$((20000 + $$ % 20000))
		cat > "$w/krb5.conf" <<EOF
[libdefaults]
	default_realm = ZOI.TEST
	dns_lookup_kdc = false
	dns_lookup_realm = false
[realms]
	ZOI.TEST = {
		kdc = 127.0.0.1:$port
	}

includedir $w/conf.d/
EOF
		mkdir "$w/conf.d"
		cat > "$w/kdc.conf" <<EOF
[kdcdefaults]
	kdc_listen = 127.0.0.1:$port
	kdc_tcp_listen = 127.0.0.1:$port
[realms]
	ZOI.TEST = {
		database_name = $w/principal
		key_stash_file = $w/stash
		acl_file = $w/kadm5.acl
	}
[dbmodules]
	db_module_dir = $ROOT/usr/lib/krb5/plugins/kdb
EOF
		export KRB5_CONFIG="$w/krb5.conf" KRB5_KDC_PROFILE="$w/kdc.conf" KRB5CCNAME="FILE:$w/ccache"
		"$B/kdb5_util" create -s -P masterpw -r ZOI.TEST
		"$B/kadmin.local" -q 'addprinc -pw userpw zoi' -r ZOI.TEST
		"$B/krb5kdc" -n -r ZOI.TEST &
		kdc=$!
		ok=0
		for i in $(seq 1 20); do
			if echo userpw | "$B/kinit" zoi@ZOI.TEST >/dev/null 2>&1; then ok=1; break; fi
			sleep 0.5
		done
		# A policy as core/crypto-policies links it: the next ticket's
		# session key follows it.
		printf '[libdefaults]\npermitted_enctypes = aes128-cts-hmac-sha1-96\n' > "$w/conf.d/crypto-policies"
		echo userpw | "$B/kinit" zoi@ZOI.TEST >/dev/null 2>&1 || ok=0
		kill "$kdc" || true
		wait "$kdc" 2>/dev/null || true
		test "$ok" = 1
		"$B/klist" -e | grep -q 'krbtgt/ZOI.TEST@ZOI.TEST'
		"$B/klist" -e | grep -q 'tkt): aes128-cts-hmac-sha1-96,'
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
