local version = ZOI.VERSION or "1.9"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"f1494e8413c022ed8ac93022c3fc3155622f1e7fd5a1d9a1a91986852565a5e620308fe525e1ba0fa549e677384d00f49efbad35a6b53765e52ec7cee13d1fd5"
-- Upstream publishes no signatures. Its release tarballs were served over
-- plain HTTP from libndp.org, which no longer resolves; this is GitHub's
-- archive of the v1.9 tag, which Arch Linux builds, pinned by hash. Its
-- sources are those of the 1.9 release tarball (compared when this hash
-- was recorded), without the generated build system.

-- As Arch Linux builds it, with its check (moved from build() to test()).

metadata({
	name = "libndp",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Library for Neighbor Discovery Protocol",
	website = "http://libndp.org/",
	git = "https://github.com/jpirko/libndp",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jiri Pirko",
		website = "https://github.com/jpirko/libndp",
	},
	bins = { "ndptool" },
	provides = { "libndp.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libndp.so.0" },
		hints = { dnf = "libndp", pacman = "libndp" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "ipv6", "networking" },
	sources = {
		-- GitHub's archive of the tag, as Arch Linux builds it (prepare()
		-- runs autogen.sh, as Arch does).
		{
			url = "https://github.com/jpirko/libndp/archive/refs/tags/v" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- autogen.sh (autoreconf), as Arch Linux runs it
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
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

local src = "libndp-" .. version

function prepare()
	-- The tag archive has no generated build system; as Arch Linux.
	once.run("prepared", function()
		sh.run([[cd "$SRC" && ./autogen.sh]], { SRC = src })
	end)
end

function build()
	-- Arch Linux's options.
	autotools.configure(src, {
		"--sysconfdir=/etc",
		"--localstatedir=/var",
		"--libexecdir=/usr/lib",
		"--disable-static",
	})
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's check, as Arch Linux runs it; then the staged library and
	-- ndptool (which needs a network interface and privileges to send).
	autotools.check(src)
	sh.run([[
		test -e "$ROOT/usr/lib/libndp.so.0"
		test -f "$ROOT/usr/include/ndp.h"
		test -f "$ROOT/usr/lib/pkgconfig/libndp.pc"
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/ndptool" --help 2>&1 | grep -qF "Available commands"
	]])
	return true
end
