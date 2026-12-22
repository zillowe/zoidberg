local version = ZOI.VERSION or "2.11.1"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Salsa's (Debian GitLab) archive of the 2.11.1 tag, as Arch Linux
-- builds; the hash matches Fedora's sources file and Alpine Linux's
-- APKBUILD (sha512). Upstream signs nothing.
local sha512 =
	"a74ca75494051b5027a0b641f1fedcc8a341dc409e17f4f509fdb48d3958ed6e6a8482f4f0217671eaa3af6fd5e608f55759faf6f71fa89fddbb065ad99cf33d"

-- Minicom, the menu-driven serial communication program (ncurses), as
-- Arch Linux builds it, with Arch's patches (patches/): the file transfer
-- programs called under lrzsz's Arch names (@main/lrzsz), a dialing fix
-- and a fix for characters wcwidth() rejects; and with the default
-- configuration in /etc/minirc.dfl.

metadata({
	name = "minicom",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A serial communication program",
	website = "https://salsa.debian.org/minicom-team/minicom",
	git = "https://salsa.debian.org/minicom-team/minicom",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Miquel van Smoorenburg and the minicom team",
		website = "https://salsa.debian.org/minicom-team/minicom",
	},
	bins = { "minicom", "runscript", "xminicom", "ascii-xfr" },
	backup = { "${usrroot}/etc/minirc.dfl" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "minicom" },
		hints = { dnf = "minicom", pacman = "minicom", apt = "minicom" },
	},
	tags = { "c", "cli", "serial", "terminal", "modem" },
	sources = {
		{
			url = "https://salsa.debian.org/minicom-team/minicom/-/archive/"
				.. version
				.. "/minicom-"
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
					"zoi:@core/gettext",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			-- xminicom is a shell script
			"zoi:@core/bash",
			"zoi:@core/glibc",
			"zoi:@core/ncurses",
		},
		optional = {
			"zoi:@main/lrzsz:for XMODEM, YMODEM and ZMODEM file transfers",
		},
	},
})

local src = "minicom-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			for p in 0001-minicom-2.9-lrzsz-rename \
				0002-dial-Fix-use-of-check_io_frontend \
				0003-window-Consider-that-wcwidth-can-return-1-on-invalid; do
				patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$p.patch"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	autotools.configure(src, { "--sysconfdir=/etc" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[install -Dm644 "$SRC/doc/minirc.dfl" "$ROOT/etc/minirc.dfl"]], { SRC = src })
	zlicense(src .. "/COPYING")
	zdoc(src .. "/AUTHORS")
	zdoc(src .. "/NEWS")
	zdoc(src .. "/README")
end

function test()
	-- Upstream has no tests: the staged minicom's version, the lrzsz
	-- names compiled in by Arch's patch, and runscript and ascii-xfr.
	sh.run(
		[[
		M="$ROOT/usr/bin/minicom"
		"$M" --version | grep -F "$VER"
		grep -aq 'lrzsz-sz -vv -b' "$M"
		test -x "$ROOT/usr/bin/runscript"
		test -x "$ROOT/usr/bin/ascii-xfr"
		readelf -d "$M" | grep -q 'libncurses'
		test -f "$ROOT/etc/minirc.dfl"
	]],
		{ VER = version }
	)
	return true
end
