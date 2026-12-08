local version = ZOI.VERSION or "0.3.2"
local sha512 = "342f20f83b8f674230fefba013505e1339dab0022e5e232c39d6763e4307088fa290b5a8e83f588e97142f5c4d190b1430288750e45f37a5fe4174d84ef85fc1"
-- Upstream publishes no signature for its release tarballs; the tarball is
-- pinned by hash, which matches Gentoo's Manifest and Fedora's sources
-- (sha512) for the same release asset.

metadata({
	name = "libverto",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Main event loop abstraction library",
	website = "https://github.com/latchset/libverto",
	git = "https://github.com/latchset/libverto",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Nathaniel McCallum and the libverto contributors",
		website = "https://github.com/latchset/libverto",
	},
	-- As Arch Linux: the libevent module is built into this package (Arch's
	-- former libverto-libevent), and `libverto-module-base` names any
	-- package shipping an event loop module.
	provides = {
		"libverto.so",
		"libverto-libevent.so",
		"libverto-module-base",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libverto-libevent.so.1", "libverto.so.1" },
		hints = { dnf = "libverto-libevent libverto", pacman = "libverto" },
	},
	tags = { "c", "library", "event-loop" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libevent",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libevent",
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
			"https://github.com/latchset/libverto/releases/download/$VER/libverto-$VER.tar.gz" \
			-o "libverto-$VER.tar.gz"
		echo "$SHA512  libverto-$VER.tar.gz" | sha512sum -c -
		tar -xf "libverto-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD: only the libevent backend (no
	-- libev or GLib module).
	cmd(
		[[
		cd "libverto-$VER"
		./configure --prefix=/usr \
			--disable-static \
			--with-libevent \
			--without-libev \
			--without-glib
		make
		make check
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "libverto-$VER"
		make DESTDIR="$ROOT" install
	]],
		opts
	)

	zlicense("libverto-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		test -L "$ROOT/usr/lib/libverto.so"
		test -f "$ROOT/usr/lib/libverto.so.1.0.0"
		test -f "$ROOT/usr/lib/libverto-libevent.so.1.0.0"
		test -f "$ROOT/usr/include/verto.h"
		test -f "$ROOT/usr/lib/pkgconfig/libverto.pc"
	]],
		opts
	)
	return true
end
