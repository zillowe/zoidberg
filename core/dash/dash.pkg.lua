local version = ZOI.VERSION or "0.5.13.5"
local sha512 = "238b639dc919c786737a8e578ebe7004d0a157512abea2c8e85553ae5fdae7927ff1a3a2b2718197481064229ea2ac914e6fd3b23a632e7d8e66f4c7b6a2e5bc"
-- Upstream publishes no signed releases; as Arch Linux, the source is
-- kernel.org's snapshot of the release tag, pinned by Arch's checksum.

metadata({
	name = "dash",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "POSIX compliant shell that aims to be as small as possible",
	website = "http://gondor.apana.org.au/~herbert/dash/",
	license = "BSD-3-Clause AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Herbert Xu and the dash contributors",
		website = "http://gondor.apana.org.au/~herbert/dash/",
	},
	-- Only /usr/bin/dash: /bin/sh stays bash's.
	bins = { "dash" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "dash" },
		hints = { dnf = "dash", pacman = "dash" },
	},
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
					"zoi:@core/libedit",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libedit",
		},
	},
})

-- As Arch Linux's dash.install: dash is a valid login shell (both paths, as
-- core/bash registers its own).
hooks({
	post_install = {
		"[ -f /etc/shells ] && grep -qe '^/bin/dash$' /etc/shells || echo '/bin/dash' >> /etc/shells",
		"[ -f /etc/shells ] && grep -qe '^/usr/bin/dash$' /etc/shells || echo '/usr/bin/dash' >> /etc/shells",
	},
	post_upgrade = {
		"[ -f /etc/shells ] && grep -qe '^/bin/dash$' /etc/shells || echo '/bin/dash' >> /etc/shells",
		"[ -f /etc/shells ] && grep -qe '^/usr/bin/dash$' /etc/shells || echo '/usr/bin/dash' >> /etc/shells",
	},
	pre_remove = {
		"[ ! -f /etc/shells ] || sed -i -e '/^\\/bin\\/dash$/d' -e '/^\\/usr\\/bin\\/dash$/d' /etc/shells",
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://git.kernel.org/pub/scm/utils/dash/dash.git/snapshot/dash-$VER.tar.gz" \
			-o "dash-$VER.tar.gz"
		echo "$SHA512  dash-$VER.tar.gz" | sha512sum -c -
		tar -xf "dash-$VER.tar.gz"
		cd "dash-$VER"
		autoreconf -fiv
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD.
	cmd(
		[[
		cd "dash-$VER"
		./configure \
			--prefix=/usr \
			--bindir=/usr/bin \
			--mandir=/usr/share/man \
			--exec-prefix="" \
			--with-libedit
		make V=1
	]],
		opts
	)
end

function package()
	cmd([[make -C "dash-$VER" DESTDIR="$ROOT" install]], opts)

	zlicense("dash-" .. version .. "/COPYING")
end

function test()
	cmd([["$ROOT/usr/bin/dash" -c 'echo $((6 * 7))' | grep -qx 42]], opts)
	return true
end
