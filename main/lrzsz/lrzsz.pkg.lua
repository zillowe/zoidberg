local version = ZOI.VERSION or "0.13.1"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Arch Linux's PKGBUILD
-- (sha512). Upstream signs nothing.
local sha512 =
	"3742fed1b8d7ad78551eb55ebe5f179a7a93d8e600f74c9e8541abf1dbd48651f886e96f0307479de7b20016772533dce756329526f5dc779fc40b983357b61c"

-- lrzsz: the X/Y/ZMODEM file transfer programs for serial lines, as Arch
-- Linux builds them, under Arch's names (lrzsz-rz, lrzsz-sz, lrzsz-rb,
-- lrzsz-sb, lrzsz-rx, lrzsz-sx), which minicom (@main/minicom) calls.

metadata({
	name = "lrzsz",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "XMODEM, YMODEM and ZMODEM file transfer protocols",
	website = "https://www.ohse.de/uwe/software/lrzsz.html",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Uwe Ohse",
		website = "https://www.ohse.de/uwe/software/lrzsz.html",
	},
	bins = { "lrzsz-rz", "lrzsz-sz", "lrzsz-rb", "lrzsz-sb", "lrzsz-rx", "lrzsz-sx" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "lrzsz", pacman = "lrzsz", apt = "lrzsz" },
	},
	tags = { "c", "cli", "serial", "modem", "file-transfer" },
	sources = {
		{
			url = "https://www.ohse.de/uwe/releases/lrzsz-" .. version .. ".tar.gz",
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
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

local src = "lrzsz-" .. version

function build()
	autotools.configure(src, {
		"--mandir=/usr/share/man",
		"--program-transform-name=s/l/lrzsz-/",
	})
	autotools.make(src)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
	zdoc(src .. "/NEWS")
	zdoc(src .. "/README")
end

function test()
	-- Arch Linux runs no tests (upstream's need a serial line): the staged
	-- programs under Arch's names, their version and manual pages.
	sh.run(
		[[
		for p in rz sz rb sb rx sx; do
			test -x "$ROOT/usr/bin/lrzsz-$p"
		done
		"$ROOT/usr/bin/lrzsz-sz" --version 2>&1 | grep -F "$VER"
		ls "$ROOT"/usr/share/man/man1/lrzsz-sz.1* >/dev/null
	]],
		{ VER = version }
	)
	return true
end
