local version = ZOI.VERSION or "2.13.3"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball, signed by the SSSD Project's key; the digest is
-- the one GitHub shows for it (sha256).
local sha256 = "ff63e45858e7ab669116348d0740670c9fcd86ced79665b0ade73f5c97b8c2a1"
local signing_key = "C13CD07FFB2DB1408E457A3CD3D21B2910CF6759"

-- The System Security Services Daemon: accounts and logins from Active
-- Directory, LDAP, FreeIPA, Kerberos and web identity providers, cached so
-- they also work offline. Built as Arch Linux builds it: the NSS, PAM, sudo,
-- autofs, SSH, subordinate ID, Kerberos, CIFS and NFS plug-ins, passkeys, the
-- Python modules, running as the sssd user, with SELinux as Fedora.
-- Nothing uses it until it is configured: realmd (@main/realmd) does that for
-- Active Directory, /etc/sssd/sssd.conf and pam_sss(8) for the rest.
-- Differences from Arch Linux: the state directories' owners come from
-- files/sssd.tmpfiles, and upstream's tests are not run (they need softhsm,
-- which is not packaged, and a user other than root); test() checks the
-- staged programs and plug-ins.

metadata({
	name = "sssd",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Accounts and logins from Active Directory, LDAP, FreeIPA and Kerberos",
	website = "https://sssd.io/",
	git = "https://github.com/SSSD/sssd",
	license = "GPL-3.0-or-later AND LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The SSSD Project",
		website = "https://sssd.io/",
	},
	bins = {
		"sss_cache",
		"sss_debuglevel",
		"sss_obfuscate",
		"sss_override",
		"sss_seed",
		"sss_ssh_authorizedkeys",
		"sss_ssh_knownhosts",
		"sssctl",
		"sssd",
	},
	backup = { "${usrroot}/etc/logrotate.d/sssd" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		commands = { "sssd" },
		libs = { "libsss_idmap.so.0" },
		hints = { dnf = "sssd", pacman = "sssd", apt = "sssd" },
	},
	tags = { "c", "daemon", "authentication", "active-directory", "ldap", "kerberos" },
	sources = {
		{
			url = "https://github.com/SSSD/sssd/releases/download/" .. version .. "/sssd-" .. version .. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/bc",
					"zoi:@core/bind:tools",
					"zoi:@core/c-ares",
					"zoi:@core/curl",
					"zoi:@core/cyrus-sasl",
					"zoi:@core/dbus",
					"zoi:@core/ding-libs",
					"zoi:@core/docbook/xml",
					"zoi:@core/docbook/xsl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/jansson",
					"zoi:@core/keyutils",
					"zoi:@core/krb5",
					"zoi:@core/libcap",
					"zoi:@core/libfido2",
					"zoi:@core/libnl",
					"zoi:@core/libselinux",
					"zoi:@core/libsemanage",
					"zoi:@core/libsemanage:dev",
					"zoi:@core/libtool",
					"zoi:@core/libunistring",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/nfs-utils:nfsidmap",
					"zoi:@core/openldap",
					"zoi:@core/openssl",
					"zoi:@core/p11-kit",
					"zoi:@core/pam",
					"zoi:@core/pcre2",
					"zoi:@core/pkgconf",
					"zoi:@core/popt",
					"zoi:@core/python",
					"zoi:@core/python/setuptools",
					"zoi:@core/shadow",
					"zoi:@core/systemd",
					"zoi:@core/util-linux:libs",
					"zoi:@main/cifs-utils",
					"zoi:@main/jose",
					"zoi:@main/samba",
					"zoi:@main/samba:ldb",
					"zoi:@main/samba:libwbclient",
					"zoi:@main/samba:smbclient",
					"zoi:@main/talloc:dev",
					"zoi:@main/tdb:dev",
					"zoi:@main/tevent:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			-- nsupdate, which keeps the computer's DNS records current.
			"zoi:@core/bind:tools",
			-- With its GSSAPI plugin, which signs in to the directory.
			"zoi:@core/cyrus-sasl",
			-- setcap, for the install hook below.
			"zoi:@core/libcap",
			"zoi:@core/c-ares",
			"zoi:@core/curl",
			"zoi:@core/dbus",
			"zoi:@core/ding-libs",
			"zoi:@core/glibc",
			"zoi:@core/jansson",
			"zoi:@core/keyutils",
			"zoi:@core/krb5",
			"zoi:@core/libfido2",
			"zoi:@core/libnl",
			"zoi:@core/libselinux",
			"zoi:@core/libsemanage",
			"zoi:@core/libunistring",
			"zoi:@core/nfs-utils:nfsidmap",
			"zoi:@core/openldap:libs",
			"zoi:@core/openssl",
			"zoi:@core/p11-kit",
			"zoi:@core/pam",
			"zoi:@core/pcre2",
			"zoi:@core/popt",
			"zoi:@core/python",
			"zoi:@core/systemd",
			"zoi:@core/util-linux:libs",
			"zoi:@main/jose",
			"zoi:@main/samba:ldb",
			"zoi:@main/samba:smbclient",
			"zoi:@main/talloc",
			"zoi:@main/tdb",
			"zoi:@main/tevent",
		},
		optional = {
			"zoi:@main/realmd:to join Active Directory domains",
			"zoi:@main/cifs-utils:for the domain's accounts on SMB mounts",
		},
	},
})

-- The helpers that read keytabs and switch users have file capabilities
-- instead of running as root, for the sssd group only. File capabilities do
-- not survive in a Zoi archive, so they are set here (chgrp clears them: it
-- comes first).
local caps = [[
	d=/usr/lib/sssd/sssd
	if [ -e "$d/krb5_child" ]; then
		[ ! -x /usr/bin/systemd-sysusers ] || /usr/bin/systemd-sysusers sssd.conf || :
		for t in krb5_child:cap_dac_read_search,cap_setgid,cap_setuid \
			ldap_child:cap_dac_read_search selinux_child:cap_setgid,cap_setuid \
			sssd_pam:cap_dac_read_search; do
			f="$d/${t%%:*}"
			if ! { chgrp sssd "$f" && chmod 0750 "$f" && setcap "${t#*:}=p" "$f"; }; then
				echo "sssd: cannot set the file capabilities of $f; Kerberos logins will fail" >&2
			fi
		done
		chgrp sssd "$d/proxy_child" && chmod 0750 "$d/proxy_child" || :
	fi
]]
hooks({
	post_install = { caps },
	post_upgrade = { caps },
})

local src = "sssd-" .. version

function build()
	once.run("built", function()
		-- As Arch Linux: C preprocessor checks for current Autoconf, the
		-- D-Bus policy in /usr/share, a locked system account.
		sh.run(
			[[
			cd "$SRC"
			# Empty in the tarball, and the Makefile wants it; Zoi's source
			# bundles have no empty directories.
			mkdir -p src/m4
			sed -i '/AM_PROG_CC_C_O/ i AC_PROG_CPP' configure.ac
			sed -i 's/^u  *sssd/u! sssd/' contrib/sssd.sysusers
			sed -i 's#/var/run/#/run/#' src/examples/logrotate* || true
			autoreconf -fi
			sed -i 's/^dbuspolicydir = $(sysconfdir)/dbuspolicydir = $(datadir)/' Makefile.in
		]],
			{ SRC = src }
		)
		autotools.configure(src, {
			"--sbindir=/usr/bin",
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--runstatedir=/run",
			"--libexecdir=/usr/lib/sssd",
			"--datadir=/usr/share",
			"--enable-pammoddir=/usr/lib/security",
			"--enable-pac-responder",
			"--with-initscript=systemd",
			"--with-os=fedora",
			"--without-python2-bindings",
			"--with-python3-bindings",
			"--with-syslog=journald",
			"--with-sssd-user=sssd",
			"--with-subid",
			"--with-passkey",
			"--with-selinux",
			"--with-tmpfilesdir=/usr/lib/tmpfiles.d",
			"--with-systemdunitdir=/usr/lib/systemd/system",
			"--with-ldb-lib-dir=/usr/lib/samba/ldb",
		})
		autotools.make(src)
	end)
end

function package()
	-- One job, as Arch Linux: the install rules race.
	autotools.install(src, { "-j1" })
	sh.run(
		[[
		find "$ROOT" -name '*.la' -delete
		rm -rf "$ROOT/etc/rc.d" "$ROOT/etc/systemd" "$ROOT/run" "$ROOT/var/run"
		install -Dm644 "$SRC/src/examples/logrotate" "$ROOT/etc/logrotate.d/sssd"
		install -Dm644 "$SRC/contrib/sssd.sysusers" "$ROOT/usr/lib/sysusers.d/sssd.conf"
		install -Dm644 "$PKGLUADIR/files/sssd.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/sssd-state.conf"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib:$ROOT/usr/lib/sssd"
		"$ROOT/usr/bin/sssd" --version | grep -qF "$VER"
		for f in libnss_sss.so.2 security/pam_sss.so libsubid_sss.so libsss_sudo.so \
			krb5/plugins/libkrb5/sssd_krb5_locator_plugin.so samba/ldb/memberof.so \
			sssd/libsss_ad.so sssd/libsss_ipa.so sssd/libsss_ldap.so \
			sssd/sssd/oidc_child sssd/sssd/passkey_child sssd/sssd/selinux_child \
			systemd/system/sssd.service systemd/system/sssd-kcm.socket; do
			test -e "$ROOT/usr/lib/$f" || { echo "missing: $f" >&2; exit 1; }
		done
		# Nothing is unresolved in the plug-ins other programs load.
		for f in libnss_sss.so.2 security/pam_sss.so; do
			! ldd "$ROOT/usr/lib/$f" | grep 'not found'
		done
		grep -q '^u! sssd' "$ROOT/usr/lib/sysusers.d/sssd.conf"
		test -f "$ROOT/usr/share/dbus-1/system.d/org.freedesktop.sssd.infopipe.conf"
		ls "$ROOT"/usr/share/man/man5/sssd.conf.5* >/dev/null
	]],
		{ VER = version }
	)
	return true
end
