local version = ZOI.VERSION or "0.3.2"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"342f20f83b8f674230fefba013505e1339dab0022e5e232c39d6763e4307088fa290b5a8e83f588e97142f5c4d190b1430288750e45f37a5fe4174d84ef85fc1"
-- Upstream publishes no signature for its release tarballs; the tarball is
-- pinned by hash, which matches Gentoo's Manifest and Fedora's sources
-- (sha512) for the same release asset.

-- As Arch Linux builds it, with its check (moved from build() to test()).

metadata({
	name = "libverto",
	repo = "core",
	version = version,
	revision = "2",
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
	sources = {
		{
			url = "https://github.com/latchset/libverto/releases/download/" .. version .. "/libverto-" .. version .. ".tar.gz",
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

local src = "libverto-" .. version

function build()
	-- Arch Linux's options: only the libevent backend (no libev or GLib
	-- module).
	autotools.configure(src, {
		"--disable-static",
		"--with-libevent",
		"--without-libev",
		"--without-glib",
	})
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (timeouts, idle, I/O, signals and children through
	-- the libevent module), as Arch Linux runs them; then the staged files.
	autotools.check(src)
	sh.run([[
		test -f "$ROOT/usr/lib/libverto.so.1.0.0"
		test -f "$ROOT/usr/lib/libverto-libevent.so.1.0.0"
		test -f "$ROOT/usr/include/verto.h"
		test -f "$ROOT/usr/lib/pkgconfig/libverto.pc"
	]])
	return true
end
