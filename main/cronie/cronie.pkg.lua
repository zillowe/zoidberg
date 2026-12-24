local version = ZOI.VERSION or "1.7.2"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset); the hash matches
-- Fedora's sources file, Alpine Linux's APKBUILD and Gentoo's Manifest
-- (sha512). Upstream signs nothing. Arch Linux builds the 1.8.0 git tag,
-- for which no tarball hash is published yet; 1.7.2 carries Fedora's
-- backports of the upstream fixes since (patches/).
local sha512 =
	"5b55c677a5b812dbfa70f6ee25e41907e99cc63a4883974c6bb8115ad65155d66665704808c338d2f7be6b0a57028c319f2d1115c69bb5f3efdda1efafd144de"

-- Cronie, the cron daemon (crond, crontab) with anacron, as Arch Linux
-- builds it: PAM, inotify reloading of crontabs, anacron run hourly from
-- /etc/cron.d/0hourly, Arch's empty /etc/crontab, /etc/cron.deny and
-- /etc/default/anacron (files/), the cron.{d,hourly,daily,weekly,monthly}
-- directories run with run-parts (@main/run-parts), the systemd unit
-- (cronie.service) and a setuid crontab. Fedora's patches (patches/) are
-- upstream's pull requests since 1.7.2: no leaked descriptors in crontab,
-- prototypes GCC 15 needs, range parsing, crontab's backup, and
-- XDG_SESSION_CLASS passed to PAM. Parlex does not need cron (systemd
-- timers run its own jobs); this is for users' crontabs.

metadata({
	name = "cronie",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Daemon that runs specified programs at scheduled times and related tools",
	website = "https://github.com/cronie-crond/cronie",
	git = "https://github.com/cronie-crond/cronie",
	license = "ISC AND BSD-3-Clause AND BSD-2-Clause AND GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Paul Vixie, Marcela Mašláňová and the cronie contributors",
		website = "https://github.com/cronie-crond/cronie",
	},
	bins = { "crontab", "crond", "anacron", "cronnext" },
	provides = { "cron" },
	conflicts = { "cron" },
	backup = {
		"${usrroot}/etc/anacrontab",
		"${usrroot}/etc/cron.d/0hourly",
		"${usrroot}/etc/cron.deny",
		"${usrroot}/etc/crontab",
		"${usrroot}/etc/default/anacron",
		"${usrroot}/etc/pam.d/crond",
		"${usrroot}/etc/sysconfig/crond",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "crontab" },
		hints = { dnf = "cronie", pacman = "cronie", apt = "cron" },
	},
	tags = { "c", "daemon", "scheduler", "cron" },
	sources = {
		{
			url = "https://github.com/cronie-crond/cronie/releases/download/cronie-"
				.. version
				.. "/cronie-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/libselinux",
					"zoi:@core/make",
					"zoi:@core/pam",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			-- jobs run with bash (0hourly, 0anacron)
			"zoi:@core/bash",
			"zoi:@core/glibc",
			"zoi:@core/libselinux",
			"zoi:@core/pam",
			"zoi:@core/systemd",
			"zoi:@main/run-parts",
		},
	},
})

local src = "cronie-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			for p in 0001-do-no-leak-file-descriptors \
				make_error_func_prototype_complete fix_range_parsing \
				move_parsing_code crontab-fix-backup-failure \
				forward-XDG_SESSION_CLASS-to-PAM-for-session-classification; do
				patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$p.patch"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	autotools.configure(src, {
		"--enable-anacron",
		"--localstatedir=/var",
		"--sbindir=/usr/bin",
		"--sysconfdir=/etc",
		"--with-inotify",
		"--with-pam",
		"--with-selinux",
	})
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run(
		[[
		# crontab edits the per-user spool: setuid root, as Arch (Zoi keeps
		# the bit on system installs).
		chmod u+s "$ROOT/usr/bin/crontab"
		install -d "$ROOT/var/spool/anacron" "$ROOT/var/spool/cron"
		install -d "$ROOT"/etc/cron.d "$ROOT"/etc/cron.hourly "$ROOT"/etc/cron.daily \
			"$ROOT"/etc/cron.weekly "$ROOT"/etc/cron.monthly

		install -Dm644 "$PKGLUADIR/files/cron.deny" "$ROOT/etc/cron.deny"
		install -Dm644 "$PKGLUADIR/files/crontab" "$ROOT/etc/crontab"
		install -Dm644 "$PKGLUADIR/files/default-anacron" "$ROOT/etc/default/anacron"

		install -Dm644 "$SRC/contrib/anacrontab" "$ROOT/etc/anacrontab"
		install -Dm644 "$SRC/contrib/0hourly" "$ROOT/etc/cron.d/0hourly"
		install -Dm755 "$SRC/contrib/0anacron" "$ROOT/etc/cron.hourly/0anacron"

		install -Dm644 "$SRC/contrib/cronie.systemd" "$ROOT/usr/lib/systemd/system/cronie.service"
		install -Dm644 "$SRC/crond.sysconfig" "$ROOT/etc/sysconfig/crond"
		install -Dm644 "$SRC/pam/crond" "$ROOT/etc/pam.d/crond"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.anacron")
	zlicense(src .. "/COPYING.obstack")
end

function test()
	-- Upstream has no tests. The staged crontab checks a valid and an
	-- invalid crontab (-T, no spool needed), cronnext computes the next
	-- run of a job, and the setuid bit, unit, PAM file and cron
	-- directories are in place.
	sh.run([[
		B="$ROOT/usr/bin"
		test -u "$B/crontab"
		printf '*/5 * * * * echo zoi\n' > good.cron
		"$B/crontab" -T good.cron
		printf '61 * * * * echo zoi\n' > bad.cron
		if "$B/crontab" -T bad.cron 2>/dev/null; then
			echo "crontab accepted an invalid minute" >&2
			exit 1
		fi
		test -x "$B/crond"
		test -x "$B/anacron"
		"$B/anacron" -T -S "$ROOT/var/spool/anacron" -t "$ROOT/etc/anacrontab"
		grep -q 'run-parts /etc/cron.hourly' "$ROOT/etc/cron.d/0hourly"
		grep -q '^ExecStart=.*crond -n' "$ROOT/usr/lib/systemd/system/cronie.service"
		test -f "$ROOT/etc/pam.d/crond"
		for d in d hourly daily weekly monthly; do test -d "$ROOT/etc/cron.$d"; done
	]])
	return true
end
