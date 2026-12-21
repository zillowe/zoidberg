local version = ZOI.VERSION or "2.8"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"00b33c9d712cf670f16dbefc963fed880088ff67f506df54fd02fdfc0f8c05d379faba5d602c8772c4dc4fd72e1fa8733777d5840784aa86e092eeb5d0f905f7"
-- Release signing key (Simon Josefsson), one of those Arch Linux lists.
local signing_key = "B1D2BD1375BECB784CF4F8C4D73CF638C53C06BE"

-- As Arch Linux builds it, from the release tarball (Arch bootstraps the
-- git tag), with upstream's test suite.

metadata({
	name = "inetutils",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A collection of common network programs",
	website = "https://www.gnu.org/software/inetutils/",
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
	bins = {
		"dnsdomainname",
		"ftp",
		"hostname",
		"rcp",
		"rlogin",
		"rsh",
		"talk",
		"telnet",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "ftp" },
		hints = { dnf = "ftp", pacman = "inetutils" },
	},
	backup = {
		"${usrroot}/etc/pam.d/rlogin",
		"${usrroot}/etc/pam.d/rsh",
	},
	tags = { "c", "cli", "networking" },
	sources = {
		-- The release tarball (Arch Linux builds the signed git tag; the
		-- tarball is the same release with its generated files included).
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/inetutils/inetutils-" .. version .. ".tar.gz",
				"https://mirrors.kernel.org/gnu/inetutils/inetutils-" .. version .. ".tar.gz",
				"https://ftp.gnu.org/gnu/inetutils/inetutils-" .. version .. ".tar.gz",
			},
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
					"zoi:@core/gcc",
					"zoi:@core/libcap",
					"zoi:@core/libxcrypt",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/pam",
					"zoi:@core/readline",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libcap",
			"zoi:@core/libxcrypt",
			"zoi:@core/ncurses",
			"zoi:@core/pam",
			"zoi:@core/readline",
		},
	},
})

local src = "inetutils-" .. version

function build()
	-- Options follow Arch Linux's PKGBUILD: the clients and daemons Arch
	-- ships, without the programs other packages provide (ping, logger,
	-- syslogd, ifconfig, traceroute, whois, inetd) or that are insecure
	-- (rexec, tftp, uucpd).
	autotools.configure(src, {
		"--libexec=/usr/bin",
		"--localstatedir=/var",
		"--sysconfdir=/etc",
		"--without-wrap",
		"--with-pam",
		"--enable-ftp",
		"--enable-ftpd",
		"--enable-telnet",
		"--enable-telnetd",
		"--enable-talk",
		"--enable-talkd",
		"--enable-rlogin",
		"--enable-rlogind",
		"--enable-rsh",
		"--enable-rshd",
		"--enable-rcp",
		"--enable-hostname",
		"--enable-dnsdomainname",
		"--disable-rexec",
		"--disable-rexecd",
		"--disable-tftp",
		"--disable-tftpd",
		"--disable-ping",
		"--disable-ping6",
		"--disable-logger",
		"--disable-syslogd",
		"--disable-inetd",
		"--disable-whois",
		"--disable-uucpd",
		"--disable-ifconfig",
		"--disable-traceroute",
	})
	-- As Arch Linux: ncurses provides tgetent through term.h.
	sh.run(
		[[
		cd "$SRC"
		sed -i '/HAVE_CURSES_TGETENT/c #define HAVE_CURSES_TGETENT 1' config.h
		sed -i '/# include <curses.h>/a # include <term.h>' telnet/telnet.c telnetd/utility.c
	]],
		{ SRC = src }
	)
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[
		rm -f "$ROOT/usr/share/info/dir"
		# rcp, rlogin and rsh get cap_net_bind_service in post_install
		# instead of setuid root.
		chmod -s "$ROOT"/usr/bin/rcp "$ROOT"/usr/bin/rlogin "$ROOT"/usr/bin/rsh

		files="$PKGLUADIR/files"
		install -Dm644 "$files/rlogin.pam" "$ROOT/etc/pam.d/rlogin"
		install -Dm644 "$files/rsh.pam" "$ROOT/etc/pam.d/rsh"
		units="$ROOT/usr/lib/systemd/system"
		for unit in ftpd.service rlogin@.service rlogin.socket rsh@.service \
			rsh.socket talk.service talk.socket telnet@.service telnet.socket; do
			install -Dm644 "$files/$unit" "$units/$unit"
		done
		install -Dm644 "$files/inetutils.sysusers" "$ROOT/usr/lib/sysusers.d/inetutils.conf"
	]])
	zlicense(src .. "/COPYING")
end

-- As Arch Linux's inetutils.install: the r-commands bind privileged ports,
-- through a capability where the filesystem supports it, else setuid.
hooks({
	post_install = {
		[[
		for prog in rcp rlogin rsh; do
			setcap cap_net_bind_service=+ep "/usr/bin/$prog" 2>/dev/null ||
				chmod u+s "/usr/bin/$prog"
		done
		]],
	},
	post_upgrade = {
		[[
		for prog in rcp rlogin rsh; do
			setcap cap_net_bind_service=+ep "/usr/bin/$prog" 2>/dev/null ||
				chmod u+s "/usr/bin/$prog"
		done
		]],
	},
})

function test()
	-- Upstream's test suite, as Arch Linux runs it; then the staged
	-- programs: hostname and dnsdomainname run, the daemons are there and
	-- report their version, and the r-commands are not setuid (the install
	-- hook gives them a capability).
	autotools.check(src)
	sh.run(
		[[
		B="$ROOT/usr/bin"
		test "$("$B/hostname")" = "$(cat /proc/sys/kernel/hostname)"
		"$B/dnsdomainname" >/dev/null || true
		for p in ftp telnet talk rcp rlogin rsh ftpd telnetd talkd rlogind rshd; do
			"$B/$p" --version | grep -qF "$VER"
		done
		for p in rcp rlogin rsh; do
			test ! -u "$B/$p"
		done
		test -f "$ROOT/etc/pam.d/rlogin"
	]],
		{ VER = version }
	)
	return true
end
