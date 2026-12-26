local version = ZOI.VERSION or "1.7.4"
local sha512 = "78dc61fe8fc865ece6aa8c7d7c49447991ced6dd87b354bf5740e55ea700480cf0ece810f8f2e46854c621117516c615fae41c1c1e3b4355afff8455c48fa49f"
-- Release signing key (Dmitry V. Levin), one of the Linux-PAM release keys
-- listed by Arch Linux.
local signing_key = "7BECFE3AF7B280BB52FF77F104BA4521C996DDE1"

metadata({
	name = "pam",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "PAM (Pluggable Authentication Modules) library",
	website = "https://github.com/linux-pam/linux-pam",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Linux-PAM developers",
		website = "https://github.com/linux-pam/linux-pam",
	},
	bins = {
		"faillock",
		"mkhomedir_helper",
		"pam_namespace_helper",
		"pam_timestamp_check",
		"pwhistory_helper",
		"unix_chkpwd",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libpam.so.0", "libpam_misc.so.0", "libpamc.so.0" },
		hints = { dnf = "pam-libs", pacman = "pam" },
	},
	backup = {
		"${usrroot}/etc/security/access.conf",
		"${usrroot}/etc/security/faillock.conf",
		"${usrroot}/etc/security/group.conf",
		"${usrroot}/etc/security/limits.conf",
		"${usrroot}/etc/security/namespace.conf",
		"${usrroot}/etc/security/namespace.init",
		"${usrroot}/etc/security/pwhistory.conf",
		"${usrroot}/etc/security/pam_env.conf",
		"${usrroot}/etc/security/time.conf",
		"${usrroot}/etc/environment",
	},
	tags = { "c", "library", "authentication", "pam" },
	sources = {
		{
			url = "https://github.com/linux-pam/linux-pam/releases/download/v" .. version .. "/Linux-PAM-" .. version .. ".tar.xz",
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
					-- Arch packaging assumes the base-devel group
					"zoi:@core/audit:dev",
					"zoi:@core/docbook/xml",
					"zoi:@core/docbook/xsl",
					"zoi:@core/docbook5-xml",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					-- pam_userdb
					"zoi:@core/gdbm",
					"zoi:@core/gettext",
					"zoi:@core/libeconf",
					"zoi:@core/libnsl",
					"zoi:@core/libselinux",
					"zoi:@core/libtirpc",
					"zoi:@core/libxcrypt",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/systemd",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/audit:libs",
			-- pam_userdb.so
			"zoi:@core/gdbm",
			"zoi:@core/glibc",
			"zoi:@core/libeconf",
			"zoi:@core/libnsl",
			"zoi:@core/libselinux",
			"zoi:@core/libtirpc",
			"zoi:@core/libxcrypt",
			"zoi:@core/pambase",
			"zoi:@core/systemd:libs",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	-- The text documentation is made by dumping HTML through w3m or elinks,
	-- which docs=enabled requires; Parlex leaves it out (as the PDF, which
	-- needs fop), so the browser becomes optional. The man pages and HTML
	-- are still built.
	cmd(
		[[
		cd "Linux-PAM-$VER"
		sed -i "/'elinks',/{n;s/required: feature_docs,/required: false,/}" meson.build
		grep -A1 "'elinks'," meson.build | grep -q "required: false,"
	]],
		opts
	)
end

function build()
	-- With --auto-features enabled, auto features become hard requirements:
	-- i18n (glibc intl + gettext), docs (xsltproc, xmllint, xmlcatalog,
	-- docbook catalogs), audit (libaudit), pam_unix (libxcrypt) and NIS
	-- support in pam_unix (libnsl + libtirpc, as in Arch). openssl defaults
	-- to disabled.
	--
	-- Beyond Arch: libeconf (as openSUSE), which reads the modules'
	-- configuration files together with their drop-in directories
	-- (/etc/security/<name>.conf.d), and pam_userdb with GDBM (as Fedora;
	-- chosen explicitly, so a Berkeley DB on the build host is never
	-- picked up), and SELinux (as Fedora: pam_selinux gives a login its
	-- context, and does nothing with SELinux off). Left off: elogind (logind is systemd's
	-- here), pwaccess (libpwaccess is not packaged) and pam_lastlog
	-- (deprecated upstream, off by default).
	cmd(
		[[
		rm -rf build
		meson setup \
			--prefix /usr \
			--libexecdir lib \
			--sbindir bin \
			--buildtype plain \
			--auto-features enabled \
			--wrap-mode nodownload \
			-D b_pie=true \
			-Dlogind=enabled \
			-Deconf=enabled \
			-Dselinux=enabled \
			-Delogind=disabled \
			-Dpam_userdb=enabled \
			-Ddb=gdbm \
			-Dpwaccess=disabled \
			-Dvendordir='' \
			"Linux-PAM-$VER" build
		meson compile -C build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		meson install -C build --destdir "$ROOT"
		install -Dm644 "$PKGLUADIR/files/pam.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/pam.conf"
		rm -f "$ROOT"/usr/share/doc/Linux-PAM/*.pdf
		chmod +s "$ROOT/usr/bin/unix_chkpwd"
		find "$ROOT" -type d -empty -delete
	]],
		opts
	)
	zlicense("Linux-PAM-" .. version .. "/COPYING")
end

function test()
	-- Upstream's test suite, as Arch Linux's check() runs it (libpam's
	-- API, the modules' option handling, pam_unix's helpers); then the
	-- staged files: the library (linking libeconf) and modules (pam_userdb
	-- linking libgdbm), unix_chkpwd set-user-ID root
	-- (pam_unix checks passwords through it), and the configuration
	-- directories.
	cmd(
		[[
		meson test -C build --print-errorlogs
		test -e "$ROOT/usr/lib/libpam.so.0"
		test -e "$ROOT/usr/lib/libpam_misc.so.0"
		readelf -d "$ROOT/usr/lib/libpam.so.0" | grep -F 'libeconf.so'
		readelf -d "$ROOT/usr/lib/security/pam_userdb.so" | grep -F 'libgdbm.so'
		for m in unix deny permit env limits faillock access namespace loginuid userdb; do
			test -f "$ROOT/usr/lib/security/pam_$m.so" || { echo "missing pam_$m.so" >&2; exit 1; }
		done
		test -u "$ROOT/usr/bin/unix_chkpwd"
		test -f "$ROOT/etc/security/limits.conf"
		test -f "$ROOT/usr/lib/tmpfiles.d/pam.conf"
		grep -q '^Version: ' "$ROOT/usr/lib/pkgconfig/pam.pc"
	]],
		opts
	)
	return true
end
