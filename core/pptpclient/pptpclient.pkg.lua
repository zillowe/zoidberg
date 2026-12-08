local version = ZOI.VERSION or "1.10.0"
local sha512 = "d2b925fb9cb5dbc4da576dce0cfae62f466576ae5b5ed7d6edeaec9be16ab6e0d17c307df43ebdc06138f1269ef61ba8910462a4629b6262c452e8287cabe41c"
-- Upstream publishes no signature for its SourceForge release tarballs; the
-- tarball is pinned by hash, which matches Gentoo's Manifest and Fedora's
-- sources (sha512) for the same file.

metadata({
	name = "pptpclient",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Client for the proprietary Microsoft Point-to-Point Tunneling Protocol, PPTP.",
	website = "https://pptpclient.sourceforge.net/",
	git = "https://github.com/quozl/pptp",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "C. Scott Ananian, James Cameron and the PPTP Client contributors",
		website = "https://pptpclient.sourceforge.net/",
	},
	bins = {
		"pptp",
		"pptpsetup",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "pptp" },
		hints = { dnf = "pptp", pacman = "pptpclient" },
	},
	backup = {
		"${usrroot}/etc/ppp/options.pptp",
	},
	tags = { "c", "cli", "vpn", "networking" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/perl",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/iproute2",
			"zoi:@core/perl",
			"zoi:@core/ppp",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://downloads.sourceforge.net/sourceforge/pptpclient/pptp-$VER.tar.gz" \
			-o "pptp-$VER.tar.gz"
		echo "$SHA512  pptp-$VER.tar.gz" | sha512sum -c -
		tar -xf "pptp-$VER.tar.gz"
		cd "pptp-$VER"

		# As Arch Linux: use the build's CFLAGS and LDFLAGS
		sed -i -e "/CFLAGS  =/ c\CFLAGS = ${CFLAGS:--O2 -pipe}" Makefile
		sed -i -e "/LDFLAGS =/ c\LDFLAGS = ${LDFLAGS:-}" Makefile

		# ip is in /usr/bin
		sed -i 's#/bin/ip#/usr/bin/ip#' routing.c

		# Binaries in /usr/bin
		sed -i "/BINDIR/s#/sbin#/bin#" Makefile

		# Difference from Arch Linux (which installs under fakeroot): the
		# build does not run as root, so `install -o root` would fail. The
		# installed files are owned by root anyway.
		sed -i 's/install -o root /install /' Makefile
	]],
		opts
	)
end

function build()
	-- The man page is made with pod2man, which Arch Linux's perl installs in
	-- /usr/bin/core_perl (makepkg's login shell has it on PATH; cmd() does not).
	cmd(
		[[
		cd "pptp-$VER"
		export PATH="$PATH:/usr/bin/core_perl"
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "pptp-$VER"
		make DESTDIR="$ROOT" install
	]],
		opts
	)

	zlicense("pptp-" .. version .. "/COPYING")
end

function test()
	cmd([["$ROOT/usr/bin/pptp" --version]], opts)
	return true
end
