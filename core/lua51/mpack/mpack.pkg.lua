local version = ZOI.VERSION or "1.0.13"
-- Upstream publishes no signature; this is GitHub's archive of the tag. The
-- hash matches Gentoo's Manifest; its sha256 matches Arch Linux's PKGBUILD.
local sha512 = "37397ac4508a91b0639a7a0844ade3e3dc6aecc77f8061a9275cbda8bbb1df3eb8dab4ba3d48048c6050897b149830e1d9f3511fa2f52c398acf42ffc8770d10"

metadata({
	name = "mpack",
	repo = "core/lua51",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Simple implementation of msgpack in C Lua 5.1",
	website = "https://github.com/libmpack/libmpack-lua",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Thiago de Arruda",
		website = "https://github.com/libmpack/libmpack-lua",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "library", "lua", "msgpack" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libmpack",
					"zoi:@core/lua51",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libmpack",
			"zoi:@core/lua51",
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
			"https://github.com/libmpack/libmpack-lua/archive/$VER.tar.gz" -o "libmpack-lua-$VER.tar.gz"
		echo "$SHA512  libmpack-lua-$VER.tar.gz" | sha512sum -c -
		tar -xf "libmpack-lua-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	-- As Arch Linux's lua51-mpack: against the system libmpack.
	cmd(
		[[
		cd "libmpack-lua-$VER"
		gcc -O2 -fPIC -DMPACK_USE_SYSTEM -I/usr/include/lua5.1 -c lmpack.c -o lmpack.o
		gcc -shared -o mpack.so lmpack.o -lmpack
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "libmpack-lua-$VER"
		install -D -m755 mpack.so "$ROOT/usr/lib/lua/5.1/mpack.so"
	]],
		opts
	)
	zlicense("libmpack-lua-" .. version .. "/LICENSE-MIT")
end

function test()
	cmd([[test -f "$ROOT/usr/lib/lua/5.1/mpack.so"]], opts)
	return true
end
