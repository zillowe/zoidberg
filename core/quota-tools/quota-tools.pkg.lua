local version = ZOI.VERSION or "4.11"
local sha512 = "84c6b520e9c06fd069ee4ead2683cc1f89ff8b888f30d8d610a3577af2ceb9ce3982a22a4b314151767dea600d76b368146adce7bdb9a180e12f054bdaaaeb3b"
-- Upstream publishes no signature. The hash matches Gentoo's Manifest; its
-- sha256 matches Arch Linux's PKGBUILD.

metadata({
	name = "quota-tools",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tools to manage kernel-level quotas in Linux",
	website = "https://sourceforge.net/projects/linuxquota/",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jan Kara",
		website = "https://sourceforge.net/projects/linuxquota/",
	},
	bins = { "convertquota", "edquota", "quot", "quota", "quota_nld", "quotacheck", "quotaoff", "quotaon", "quotastats", "repquota", "rpc.rquotad", "setquota", "warnquota", "xqmstats" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "quota" },
		hints = { dnf = "quota", pacman = "quota-tools" },
	},
	backup = { "${usrroot}/etc/quotagrpadmins", "${usrroot}/etc/quotatab", "${usrroot}/etc/warnquota.conf" },
	tags = { "c", "cli", "filesystem", "quota" },
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/sourceforge/linuxquota/quota-" .. version .. ".tar.gz",
				"https://distfiles.gentoo.org/distfiles/c3/quota-" .. version .. ".tar.gz",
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
					"zoi:@core/dbus",
					"zoi:@core/e2fsprogs",
					"zoi:@core/gcc",
					"zoi:@core/openldap:libs",
					"zoi:@core/libnl",
					"zoi:@core/libtirpc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/rpcsvc-proto",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/dbus",
			"zoi:@core/e2fsprogs",
			"zoi:@core/glibc",
			"zoi:@core/libnl",
			"zoi:@core/libtirpc",
			"zoi:@core/openldap:libs",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, TOP = "quota-" .. version } }

function build()
	cmd(
		[[
		cd "$TOP"
		./configure --prefix=/usr --sysconfdir=/etc
		make
		# As Arch Linux: the license statement at the top of quota.c.
		head -33 quota.c > LICENSE
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "$TOP"
		make DESTDIR="$ROOT" sbindir=/usr/bin root_sbindir=/usr/bin STRIP="" install
		rm -r "$ROOT/usr/include"
	]],
		opts
	)
	zlicense("quota-" .. version .. "/LICENSE")
end

function test()
	-- The tools need root and a file system with quotas to do anything;
	-- this checks the version they report and that the set is complete
	-- with its man pages (the headers belong to glibc).
	cmd(
		[[
		"$ROOT/usr/bin/quota" -V 2>&1 | grep -qF "version $VER"
		for t in quota quotacheck quotaon quotaoff edquota repquota setquota warnquota; do
			test -x "$ROOT/usr/bin/$t" || { echo "missing $t" >&2; exit 1; }
		done
		test -f "$ROOT/usr/share/man/man1/quota.1"
		test ! -e "$ROOT/usr/include"
	]],
		opts
	)
	return true
end
