local version = ZOI.VERSION or "3.2.5"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball, from Debian's archive (upstream's own site,
-- software.calhariz.com, serves it over plain http only); the hash
-- matches Fedora's sources file and Alpine Linux's APKBUILD (sha512), and
-- the tarball is checked against upstream's signature with the key Arch
-- Linux lists (Jose M Calhariz; the copy committed here is the one from
-- keyserver.ubuntu.com, whose self-signatures extend its expiry to 2027 —
-- the copy in Arch's repository expired in 2023).
local sha512 =
	"542e8948bbdc1d06934070cbfe242688b541ef6342c6b0351255f8b9d7a3ed915a9304b5cf5442dfc15845b3d2b926ebecbfc5bccd204519d0a2775b27f8139c"
local signing_key = "464BC7CD439FEE5E8B4098A0348A778D6885EF8F"

-- at, batch, atq and atrm with the atd daemon, as Arch Linux builds them:
-- PAM (Arch's atd.pam, files/), the job and spool directories in
-- /var/spool/atd, the systemd unit (atd.service), and job output mailed
-- through /usr/bin/sendmail when a mail transfer agent provides one.
-- Upstream's install rules set owners, which needs a root build (Arch
-- builds under fakeroot): they are recorded with zchown instead — at is
-- setuid and setgid daemon, and the spool belongs to daemon (systemd's
-- basic sysusers define the user and group).

metadata({
	name = "at",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "AT and batch delayed command scheduling utility and daemon",
	website = "https://salsa.debian.org/debian/at",
	git = "https://salsa.debian.org/debian/at",
	license = "GPL-2.0-or-later AND ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Thomas Koenig and the at maintainers",
		website = "https://salsa.debian.org/debian/at",
	},
	bins = { "at", "atq", "atrm", "batch", "atd", "atrun" },
	backup = {
		"${usrroot}/etc/at.deny",
		"${usrroot}/etc/pam.d/atd",
		"${usrroot}/var/spool/atd/.SEQ",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "at", "batch" },
		hints = { dnf = "at", pacman = "at", apt = "at" },
	},
	tags = { "c", "daemon", "scheduler" },
	sources = {
		{
			url = "https://deb.debian.org/debian/pool/main/a/at/at_" .. version .. ".orig.tar.gz",
			name = "at-" .. version .. ".tar.gz",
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
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/libselinux",
					"zoi:@core/make",
					"zoi:@core/pam",
					"zoi:@core/systemd",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			-- batch is a shell script
			"zoi:@core/bash",
			"zoi:@core/glibc",
			"zoi:@core/libselinux",
			"zoi:@core/pam",
		},
	},
})

service({
	units = {
		systemd = { "atd.service" },
	},
})

local src = "at-" .. version

function prepare()
	once.run("prepared", function()
		-- No owners in the install rules (recorded in package() instead).
		sh.run(
			[[
			cd "$SRC"
			sed -E -i \
				-e '/^\tchown /d' \
				-e '/INSTALL|install/s/ -[og] (root|\$\(DAEMON_(USER|GROUP)NAME\))//g' \
				Makefile.in
			if grep -nE '\$\(INSTALL\).* -[og] ' Makefile.in; then exit 1; fi
		]],
			{ SRC = src }
		)
	end)
end

function build()
	sh.run(
		[[
		cd "$SRC"
		SENDMAIL=/usr/bin/sendmail ./configure \
			--prefix=/usr \
			--sbindir=/usr/bin \
			--with-jobdir=/var/spool/atd \
			--with-atspool=/var/spool/atd \
			--with-systemdsystemunitdir=/usr/lib/systemd/system \
			--with-selinux
		# As Arch Linux: warnings off, one job (the build is not
		# parallel-safe).
		make CFLAGS="${CFLAGS:--O2} -w"
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		make -C "$SRC" DESTDIR="$ROOT" docdir=/usr/share/doc install
		install -Dm644 "$PKGLUADIR/files/atd.pam" "$ROOT/etc/pam.d/atd"
		chmod 6755 "$ROOT/usr/bin/at"
		chmod 1770 "$ROOT/var/spool/atd"
		chmod 600 "$ROOT/var/spool/atd/.SEQ"
		chmod 640 "$ROOT/etc/at.deny"
	]],
		{ SRC = src }
	)
	zchown("${usrroot}/usr/bin/at", "daemon", "daemon")
	zchown("${usrroot}/var/spool/atd", "daemon", "daemon")
	zchown("${usrroot}/var/spool/atd/.SEQ", "daemon", "daemon")
	zchown("${usrroot}/etc/at.deny", "root", "daemon")
	zlicense(src .. "/Copyright")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests need a running atd: the staged at's version, the
	-- mail command and directories compiled in, the modes of the setuid
	-- program and the spool, and the unit.
	sh.run(
		[[
		B="$ROOT/usr/bin"
		"$B/at" -V 2>&1 | grep -F "$VER"
		grep -aq '/usr/bin/sendmail' "$B/atd"
		grep -aq '/var/spool/atd' "$B/at"
		test -u "$B/at" && test -g "$B/at"
		test "$(stat -c %a "$ROOT/var/spool/atd")" = 1770
		test -L "$B/atq" && test -L "$B/atrm"
		grep -q '^ExecStart=/usr/bin/atd' "$ROOT/usr/lib/systemd/system/atd.service"
		test -f "$ROOT/etc/pam.d/atd"
	]],
		{ VER = version }
	)
	return true
end
