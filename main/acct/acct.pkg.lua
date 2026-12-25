local version = ZOI.VERSION or "6.6.4"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNU's release tarball; the hash matches Fedora's sources file and Alpine
-- Linux's APKBUILD (sha512). Arch Linux does not package acct, so there is
-- no validated signing key to check GNU's signature with: the tarball is
-- pinned by hash.
local sha512 =
	"413aa446caece8fd773c92e2995bbaa034f63dd0ced521815a676c49f118e02982862b9c0ab7e60be5212c87d1e82ba6325bda212cf4857392a068d359a1e2c2"

-- GNU Accounting Utilities (Fedora's psacct): accton turns the kernel's
-- process accounting on, sa and lastcomm summarise and list the commands
-- run, ac reports login time from wtmp. Built as Fedora builds it (Arch
-- Linux does not package it): the multi-format reader, Fedora's patches
-- (patches/: the Texinfo manual, a crash on an incomplete record, the
-- lastcomm manual, a buffer overflow, the /var/account file locations,
-- GCC 15 prototypes) and Fedora's systemd unit (psacct.service, files/)
-- with its logrotate rule. `last` is left out, as Fedora: util-linux
-- (@core/util-linux) ships it.

metadata({
	name = "acct",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Utilities for monitoring process activities",
	website = "https://www.gnu.org/software/acct/",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.fsf.org",
	},
	bins = { "ac", "accton", "dump-acct", "dump-utmp", "lastcomm", "sa" },
	backup = { "${usrroot}/etc/logrotate.d/psacct" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "lastcomm", "sa", "accton" },
		hints = { dnf = "psacct", apt = "acct" },
	},
	tags = { "c", "cli", "accounting", "system" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/acct/acct-" .. version .. ".tar.gz",
				"https://mirrors.kernel.org/gnu/acct/acct-" .. version .. ".tar.gz",
				"https://ftp.gnu.org/gnu/acct/acct-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/tar",
					"zoi:@core/texinfo",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			-- accton-create is a shell script
			"zoi:@core/bash",
		},
		optional = {
			"zoi:@core/logrotate:for rotating /var/account/pacct",
		},
	},
})

service({
	units = {
		systemd = { "psacct.service" },
	},
})

local src = "acct-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			for p in psacct-6.6.2-unnumberedsubsubsec \
				psacct-6.6.1-SEGV-when-record-incomplete \
				psacct-6.6.4-lastcomm-manpage-pid-twice \
				psacct-6.6.4-sprintf-buffer-overflow \
				psacct-6.6.4-specfile-tweaks-file-locs f42-fix-ftbfs; do
				patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$p.patch"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	autotools.configure(src, { "--enable-linux-multiformat" })
	autotools.make(src)
end

function package()
	-- Upstream's install rules do not honour DESTDIR: the directories are
	-- passed as Fedora passes them.
	sh.run(
		[[
		mkdir -p "$ROOT/usr/bin" "$ROOT/usr/share/man/man8"
		make -C "$SRC" install prefix="$ROOT/usr" \
			bindir="$ROOT/usr/bin" sbindir="$ROOT/usr/bin" \
			infodir="$ROOT/usr/share/info" mandir="$ROOT/usr/share/man"
		cp "$SRC/dump-acct.8" "$ROOT/usr/share/man/man8/"
		rm -f "$ROOT/usr/share/info/dir"
		rm -f "$ROOT/usr/bin/last" "$ROOT"/usr/share/man/man1/last.1*

		install -d "$ROOT/var/account"
		install -Dm755 "$PKGLUADIR/files/accton-create" "$ROOT/usr/lib/psacct/accton-create"
		sed -e 's|/usr/sbin/|/usr/bin/|g' -e 's|/usr/libexec/|/usr/lib/|g' \
			"$PKGLUADIR/files/psacct.service" > psacct.service
		install -Dm644 psacct.service "$ROOT/usr/lib/systemd/system/psacct.service"
		install -d "$ROOT/etc/logrotate.d"
		sed -e 's|%{_bindir}|/usr/bin|g' -e 's|%{_sbindir}|/usr/bin|g' \
			"$PKGLUADIR/files/psacct-logrotate.in" > "$ROOT/etc/logrotate.d/psacct"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zdoc(src .. "/NEWS")
	zdoc(src .. "/README")
end

function test()
	-- Upstream has no tests, and turning accounting on needs root: the
	-- staged programs, the accounting file location from Fedora's patch,
	-- the unit pointing at the staged accton, and no `last`.
	sh.run(
		[[
		B="$ROOT/usr/bin"
		"$B/sa" --version 2>&1 | grep -F "$VER"
		"$B/lastcomm" --version 2>&1 | grep -F "$VER"
		"$B/ac" --version 2>&1 | grep -F "$VER"
		test -x "$B/accton"
		grep -aq '/var/account/pacct' "$B/lastcomm"
		grep -q '^ExecStart=/usr/bin/accton /var/account/pacct' "$ROOT/usr/lib/systemd/system/psacct.service"
		grep -q '^ExecStartPre=/usr/lib/psacct/accton-create' "$ROOT/usr/lib/systemd/system/psacct.service"
		if grep -q '%{' "$ROOT/etc/logrotate.d/psacct"; then exit 1; fi
		test ! -e "$B/last"
		# lastcomm reads an empty accounting file without complaint.
		: > empty.pacct
		"$B/lastcomm" -f empty.pacct
	]],
		{ VER = version }
	)
	return true
end
