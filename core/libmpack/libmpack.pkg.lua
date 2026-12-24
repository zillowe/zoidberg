local version = ZOI.VERSION or "1.0.5"
local sh = REQUIRE("sh")
local sha512 =
	"6e30edafcacfb580b410bc6749ed7fe8f18b3be0cb98959339853e77bc3ec0cda6df08a0f1f22768cfc773458a2ea6bcef4f0421eea55cf56c58981d13711a04"
-- Upstream publishes no signature; this is GitHub's archive of the tag. The
-- hash matches Arch Linux's PKGBUILD and Gentoo's Manifest.

-- As Arch Linux builds it: upstream's Makefile with its default
-- configuration (its "debug" one adds -O0 -DDEBUG before the registry's
-- flags, whose -O2 wins). Arch runs no tests; test() runs upstream's TAP
-- suite.

metadata({
	name = "libmpack",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Simple implementation of msgpack in C",
	website = "https://github.com/libmpack/libmpack",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Thiago de Arruda",
		website = "https://github.com/libmpack/libmpack",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libmpack.so.0" },
		hints = { pacman = "libmpack" },
	},
	provides = { "libmpack.so" },
	tags = { "c", "library", "msgpack", "serialization" },
	sources = {
		{
			url = "https://github.com/libmpack/libmpack/archive/" .. version .. ".tar.gz",
			name = "libmpack-" .. version .. ".tar.gz",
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
					"zoi:@core/libtool",
					"zoi:@core/make",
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

local src = "libmpack-" .. version

function build()
	sh.run([[make -C "$SRC" lib-bin]], { SRC = src })
end

function package()
	sh.run(
		[[
		make -C "$SRC" DESTDIR="$ROOT" PREFIX=/usr install
		rm -f "$ROOT"/usr/lib/*.la "$ROOT"/usr/lib/*.a
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE-MIT")
end

function test()
	-- Upstream's TAP test suite (encoding, decoding and the RPC layer);
	-- then the staged library and header.
	sh.run(
		[[
		make -C "$SRC" test
		ls "$ROOT"/usr/lib/libmpack.so.0* >/dev/null
		test -f "$ROOT/usr/include/mpack.h"
	]],
		{ SRC = src }
	)
	return true
end
