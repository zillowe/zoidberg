local version = ZOI.VERSION or "1.0.5"
local sha512 = "6e30edafcacfb580b410bc6749ed7fe8f18b3be0cb98959339853e77bc3ec0cda6df08a0f1f22768cfc773458a2ea6bcef4f0421eea55cf56c58981d13711a04"
-- Upstream publishes no signature; this is GitHub's archive of the tag. The
-- hash matches Arch Linux's PKGBUILD and Gentoo's Manifest.

metadata({
	name = "libmpack",
	repo = "core",
	version = version,
	revision = "1",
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
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "libmpack-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors "https://github.com/libmpack/libmpack/archive/$VER.tar.gz" -o "libmpack-$VER.tar.gz"
		echo "$SHA512  libmpack-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	cmd(
		[[
		tar -xf "libmpack-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "$TOP"
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "$TOP"
		make DESTDIR="$ROOT" PREFIX=/usr install
		rm -f "$ROOT"/usr/lib/*.la "$ROOT"/usr/lib/*.a
	]],
		opts
	)
	zlicense("libmpack-" .. version .. "/LICENSE-MIT")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/libmpack.so*
	]],
		opts
	)
	return true
end
