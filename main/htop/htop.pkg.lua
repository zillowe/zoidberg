local version = ZOI.VERSION or "3.5.3"
local sha512 = "54def5519eb63493740542012f29d3e9f31d58d9438fae63ac59cfb2d9bcab2139505130466ccdf4447217f0ac076234ef4e1c4eb760a502ee1aa5fedf02cb19"
-- Upstream signs its git tags but not the release tarball; the tarball is
-- pinned by hash, which matches Gentoo's Manifest (sha512).

metadata({
	name = "htop",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Interactive process viewer",
	website = "https://htop.dev/",
	git = "https://github.com/htop-dev/htop",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Hisham Muhammad and the htop contributors",
		website = "https://htop.dev/",
	},
	bins = { "htop" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "htop" },
		hints = { dnf = "htop", pacman = "htop" },
	},
	tags = { "c", "cli", "monitoring", "process" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libcap",
					"zoi:@core/libnl",
					-- Headers only; libsensors is loaded with dlopen().
					"zoi:@core/lm_sensors",
					"zoi:@core/make",
					"zoi:@core/ncurses",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libcap",
			-- Loaded with dlopen() for delay accounting, as Arch requires it.
			"zoi:@core/libnl",
			"zoi:@core/ncurses",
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
			"https://github.com/htop-dev/htop/releases/download/$VER/htop-$VER.tar.xz" \
			-o "htop-$VER.tar.xz"
		echo "$SHA512  htop-$VER.tar.xz" | sha512sum -c -
		tar -xf "htop-$VER.tar.xz"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD (which builds the git tag and so
	-- runs autoreconf first; the release tarball ships its configure),
	-- without --enable-openvz and --enable-vserver, which htop's configure
	-- no longer has (they only produce warnings), and without Arch's
	-- "-arch" version suffix.
	cmd(
		[[
		cd "htop-$VER"
		./configure \
			--prefix=/usr \
			--sysconfdir=/etc \
			--enable-affinity \
			--enable-capabilities \
			--enable-delayacct \
			--enable-sensors \
			--enable-unicode
		make
	]],
		opts
	)
end

function package()
	cmd([[make -C "htop-$VER" DESTDIR="$ROOT" install]], opts)

	zlicense("htop-" .. version .. "/COPYING")
end

function test()
	cmd([["$ROOT/usr/bin/htop" --version | grep -q "htop $VER"]], opts)
	return true
end
