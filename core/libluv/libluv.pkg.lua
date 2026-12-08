local version = ZOI.VERSION or "1.53.0.1"
local sha512 = "28885604d0be3567bdd49eae522a83d6b1b610e3880d5563211fa7f25cb30f111f7d15503a29bcba5868f287cdb2df28d1cfc31415dc0465249c4fdaa4f6dc91"
-- Upstream publishes no signatures. The release tarball (it bundles the
-- lua-compat-5.3 headers luv builds with) is pinned by hash, which matches
-- Arch Linux's PKGBUILD (sha256). Upstream versions are 1.53.0-1, written
-- 1.53.0.1 here as in Arch.
local upver = string.gsub(version, "%.(%d+)$", "-%1")

metadata({
	name = "libluv",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Bare libuv bindings for Lua",
	website = "https://github.com/luvit/luv",
	git = "https://github.com/luvit/luv",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Luvit Authors",
		website = "https://luvit.io/",
	},
	provides = { "libluv.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libluv.so.1" },
		hints = { dnf = "libluv", pacman = "libluv" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "lua", "libuv" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libuv",
					"zoi:@core/luajit",
					"zoi:@core/ninja",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/libuv",
			"zoi:@core/luajit",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { UPVER = upver, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/luvit/luv/releases/download/$UPVER/luv-$UPVER.tar.gz" \
			-o "luv-$UPVER.tar.gz"
		echo "$SHA512  luv-$UPVER.tar.gz" | sha512sum -c -
		tar -xf "luv-$UPVER.tar.gz"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's libluv: the shared library linked to the
	-- system libuv and LuaJIT. Arch's Lua module packages from the same
	-- source (lua-luv, lua51-luv...) are not built.
	cmd(
		[[
		cmake -G Ninja \
			-B build \
			-DWITH_SHARED_LIBUV=ON \
			-DLUA_BUILD_TYPE=System \
			-DBUILD_MODULE=OFF \
			-DBUILD_SHARED_LIBS=ON \
			-DCMAKE_INSTALL_PREFIX=/usr \
			"luv-$UPVER"
		ninja -C build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		DESTDIR="$ROOT" ninja -C build install
	]],
		opts
	)

	zlicense("luv-" .. upver .. "/LICENSE.txt")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libluv.so"
		test -e "$ROOT/usr/include/luv/luv.h"
	]],
		opts
	)
	return true
end
