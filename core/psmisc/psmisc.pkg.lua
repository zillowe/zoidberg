local version = ZOI.VERSION or "23.7"
local sha512 = "8180d24355b3b0f3102044916d078b1aa9a1af3d84f1e14db79e33e505390167012adbb1a8a5f47a692f3a14aba1eb5f1f8f37f328392e8635b89966af9b2128"
-- Release signing key (Craig Small), as listed by Arch Linux.
local signing_key = "5D2FB320B825D93904D205193938F96BDF50FEA5"

metadata({
	name = "psmisc",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "Miscellaneous procfs tools (fuser, killall, pstree)",
	website = "https://gitlab.com/psmisc/psmisc",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Craig Small and others",
		website = "https://gitlab.com/psmisc/psmisc",
	},
	bins = {
		"fuser",
		"killall",
		"peekfd",
		"prtstat",
		"pslog",
		"pstree",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "fuser" },
		hints = { dnf = "psmisc", pacman = "psmisc" },
	},
	tags = { "c", "cli", "process" },
	sources = {
		{
			url = "https://downloads.sourceforge.net/project/psmisc/psmisc/psmisc-" .. version .. ".tar.xz",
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
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/libselinux",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/po4a",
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
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	cmd(
		[[
		cd "psmisc-$VER"

		./configure --prefix=/usr --enable-selinux
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd([[make -C "psmisc-$VER" DESTDIR="$ROOT" install]], opts)

	zlicense("psmisc-" .. version .. "/COPYING")
end

function test()
	-- On a process of its own (a copy of sleep with a name nothing else
	-- has): fuser finds it holding a file open, pstree shows it under this
	-- shell, and killall ends it by name.
	cmd(
		[[
		B="$ROOT/usr/bin"
		"$B/pstree" -V 2>&1 | grep -qF "$VER"
		w="$(mktemp -d "$PWD/psmisc-test.XXXXXX")"
		cp "$(command -v sleep)" "$w/zoisleeper"
		"$w/zoisleeper" 60 3>"$w/held" &
		pid=$!
		n=0
		while [ ! -e "/proc/$pid/fd/3" ] && [ "$n" -lt 50 ]; do
			sleep 0.1
			n=$((n + 1))
		done
		"$B/fuser" "$w/held" 2>/dev/null | grep -qw "$pid"
		"$B/pstree" -p $$ | grep -qF "zoisleeper($pid)"
		"$B/killall" zoisleeper
		set +e
		wait "$pid"
		rc=$?
		set -e
		test "$rc" = 143
		rm -rf "$w"
	]],
		opts
	)
	return true
end
