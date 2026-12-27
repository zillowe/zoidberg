local version = ZOI.VERSION or "4.0.8"
local sha512 = "782ce297428eba9310046bf1d32bf6bf7bcb8712ad4e18c4a8f0e6dbc2a367182ad6794198ede107a0eb926afdade65e80a7d4157e699e3286ba1a118b8790ea"
-- Release signing key (Craig Small), as listed by Arch Linux.
local signing_key = "5D2FB320B825D93904D205193938F96BDF50FEA5"

metadata({
	name = "procps-ng",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Utilities for monitoring your system and its processes (ps, top, free, etc.)",
	website = "https://gitlab.com/procps-ng/procps",
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Craig Small and others",
		website = "https://gitlab.com/procps-ng/procps",
	},
	bins = {
		"free",
		"pgrep",
		"pkill",
		"pmap",
		"ps",
		"pwdx",
		"slabtop",
		"sysctl",
		"tload",
		"top",
		"vmstat",
		"w",
		"watch",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libproc2.so.1" },
		hints = { dnf = "procps-ng", pacman = "procps-ng" },
	},
	tags = { "c", "cli", "process", "monitoring" },
	sources = {
		{
			url = "https://downloads.sourceforge.net/project/procps-ng/Production/procps-ng-" .. version .. ".tar.xz",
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
					"zoi:@core/diffutils",
					-- upstream's test suite, run by test()
					"zoi:@core/dejagnu",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/libselinux",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/pkgconf",
					"zoi:@core/po4a",
					"zoi:@core/systemd",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libselinux",
			"zoi:@core/ncurses",
			"zoi:@core/systemd:libs",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	cmd(
		[[
		cd "procps-ng-$VER"

		./configure \
			--prefix=/usr \
			--sysconfdir=/etc \
			--libdir=/usr/lib \
			--bindir=/usr/bin \
			--sbindir=/usr/bin \
			--enable-watch8bit \
			--with-systemd \
			--enable-libselinux \
			--disable-modern-top \
			--disable-kill

		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd([[make -C "procps-ng-$VER" DESTDIR="$ROOT" install]], opts)

	zlicense("procps-ng-" .. version .. "/COPYING")
	zlicense("procps-ng-" .. version .. "/COPYING.LIB")
end

function test()
	-- Upstream's test suite (DejaGnu), as Arch Linux's check() runs it;
	-- then the staged tools, with the staged libproc2, on this machine's
	-- /proc: ps finds this shell, pgrep a process by its command line,
	-- and free and uptime read the system's counters.
	cmd(
		[[
		make -C "procps-ng-$VER" check
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		B="$ROOT/usr/bin"
		"$B/ps" --version | grep -qF "$VER"
		test "$("$B/ps" -o pid= -p $$ | tr -d ' ')" = "$$"
		sleep 30 &
		pid=$!
		"$B/pgrep" -x sleep | grep -qx "$pid"
		kill "$pid"
		"$B/free" -b | grep -q '^Mem: '
		"$B/uptime" | grep -q 'load average'
	]],
		opts
	)
	return true
end
