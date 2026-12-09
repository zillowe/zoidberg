local version = ZOI.VERSION or "0.96"
local sha512 = "893c5f4623ba437bca309633ce1911c900e33a51252fce5f68ea8e74885302f744198e5616ba0155b4e09fb34eedba7e41ac4507403dc9d657e295ccf66c7d31"
-- Upstream publishes no release tarball of its own: this is GitHub's
-- archive of the v<version> tag, as Arch Linux and Gentoo build it. The hash
-- matches Arch's PKGBUILD, Gentoo's Manifest and Alpine Linux's APKBUILD
-- (sha512).

metadata({
	name = "mtr",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Combines the functionality of traceroute and ping into one tool (CLI version)",
	website = "https://www.bitwizard.nl/mtr/",
	git = "https://github.com/traviscross/mtr",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Matt Kimball, Roger Wolff and the mtr contributors",
		website = "https://github.com/traviscross/mtr",
	},
	bins = { "mtr", "mtr-packet" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "mtr" },
		hints = { dnf = "mtr", pacman = "mtr" },
	},
	tags = { "c", "cli", "networking", "diagnostics" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/jansson",
					"zoi:@core/libcap",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/jansson",
			-- Also setcap, for the install hook.
			"zoi:@core/libcap",
			"zoi:@core/ncurses",
		},
		optional = {
			"zoi:@core/bash-completion: bash completion support",
		},
	},
})

-- As Arch Linux's mtr.install: mtr-packet sends raw packets as an
-- unprivileged user through file capabilities.
hooks({
	post_install = {
		"setcap cap_net_bind_service,cap_net_raw+ep /usr/bin/mtr-packet",
	},
	post_upgrade = {
		"setcap cap_net_bind_service,cap_net_raw+ep /usr/bin/mtr-packet",
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/traviscross/mtr/archive/refs/tags/v$VER.tar.gz" \
			-o "mtr-$VER.tar.gz"
		echo "$SHA512  mtr-$VER.tar.gz" | sha512sum -c -
		tar -xf "mtr-$VER.tar.gz"
		cd "mtr-$VER"
		# As Arch Linux: the archive has no generated configure, and the
		# version comes from .tarball-version outside a git checkout.
		echo "$VER" > .tarball-version
		autoreconf -fi
	]],
		opts
	)
end

function build()
	-- As Arch Linux's mtr (CLI) package: no GTK interface.
	cmd(
		[[
		cd "mtr-$VER"
		./configure \
			--prefix=/usr \
			--without-gtk \
			--sbindir=/usr/bin
		make
	]],
		opts
	)
end

function package()
	cmd([[make -C "mtr-$VER" DESTDIR="$ROOT" install]], opts)

	zlicense("mtr-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		"$ROOT/usr/bin/mtr" --version | grep -qF "mtr $VER"
		# mtr-packet needs raw sockets (the capabilities the install hook
		# grants), which the build does not have.
		test -x "$ROOT/usr/bin/mtr-packet"
	]],
		opts
	)
	return true
end
