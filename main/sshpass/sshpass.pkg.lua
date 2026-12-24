local version = ZOI.VERSION or "1.10"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Upstream's SourceForge release tarball; the hash matches Arch Linux's
-- PKGBUILD (sha256). Upstream signs nothing.
local sha256 = "ad1106c203cbb56185ca3bad8c6ccafca3b4064696194da879f81c8d7bdfeeda"

-- sshpass, which answers ssh's password prompt non-interactively (from an
-- argument, a file, a file descriptor or the environment), as Arch Linux
-- builds it. NetworkManager's SSH plugin (@main/networkmanager-ssh) uses
-- it for password authentication. Upstream has no test suite.

metadata({
	name = "sshpass",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Fool ssh into accepting an interactive password non-interactively",
	website = "https://sourceforge.net/projects/sshpass/",
	git = "https://sourceforge.net/p/sshpass/code-git/",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Shachar Shemesh",
		website = "https://sourceforge.net/projects/sshpass/",
	},
	bins = { "sshpass" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "sshpass" },
		hints = { dnf = "sshpass", pacman = "sshpass", apt = "sshpass" },
	},
	tags = { "c", "cli", "ssh", "automation" },
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/sshpass/sshpass-" .. version .. ".tar.gz",
				"https://distfiles.gentoo.org/distfiles/c9/sshpass-" .. version .. ".tar.gz",
			},
			sha256 = sha256,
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
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/openssh",
		},
	},
})

local src = "sshpass-" .. version

function build()
	autotools.configure(src, {})
	autotools.make(src)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	sh.run(
		[[
		"$ROOT/usr/bin/sshpass" -V | grep -qF "$VER"
		test -f "$ROOT/usr/share/man/man1/sshpass.1"
		# A password from the environment, for a command that asks none.
		SSHPASS=x "$ROOT/usr/bin/sshpass" -e true </dev/null
	]],
		{ VER = version }
	)
	return true
end
