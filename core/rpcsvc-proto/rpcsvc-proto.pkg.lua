local version = ZOI.VERSION or "1.4.4"
local sha512 = "0138ac8fb2d8de3cb56f661bd1b6435fa0a35d3bd12c5cb7081c9ae1701e3620f47fe3dd002263db456655b61316749768e9a1a44325a1a6a542beae364a0393"
-- Upstream publishes no signature. The hash matches Gentoo's Manifest
-- (Arch Linux builds GitHub's archive of the tag; this is the release
-- tarball, with its configure script).

metadata({
	name = "rpcsvc-proto",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "rpcsvc protocol definitions from glibc, and rpcgen",
	website = "https://github.com/thkukuk/rpcsvc-proto",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Thorsten Kukuk",
		website = "https://github.com/thkukuk/rpcsvc-proto",
	},
	bins = { "rpcgen" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "rpcgen" },
		hints = { dnf = "rpcgen", pacman = "rpcsvc-proto" },
	},
	tags = { "c", "cli", "rpc", "headers" },
	sources = {
		{
			url = "https://github.com/thkukuk/rpcsvc-proto/releases/download/v" .. version .. "/rpcsvc-proto-" .. version .. ".tar.xz",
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
local opts = { check = true, env = { VER = version, TOP = "rpcsvc-proto-" .. version } }

function build()
	cmd(
		[[
		cd "$TOP"
		./configure --prefix=/usr
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "$TOP"
		make DESTDIR="$ROOT" install
	]],
		opts
	)
	zlicense("rpcsvc-proto-" .. version .. "/COPYING")
end

function test()
	-- The protocol definitions, and the staged rpcgen generating a header
	-- and the XDR routines from an interface definition of its own.
	cmd(
		[[
		test -f "$ROOT/usr/include/rpcsvc/rquota.x"
		test -f "$ROOT/usr/include/rpcsvc/rquota.h"
		w="$(mktemp -d "$PWD/rpcgen-test.XXXXXX")"
		cat > "$w/zoi.x" <<'X'
struct pkg {
	string name<64>;
	int revision;
};
program ZOIPROG {
	version ZOIVERS {
		int ZOI_REVISION(pkg) = 1;
	} = 1;
} = 0x20001234;
X
		cd "$w"
		"$ROOT/usr/bin/rpcgen" -h -o zoi.h zoi.x
		grep -q 'struct pkg {' zoi.h
		grep -q 'zoi_revision_1' zoi.h
		"$ROOT/usr/bin/rpcgen" -c -o zoi_xdr.c zoi.x
		grep -q 'xdr_pkg' zoi_xdr.c
		cd - >/dev/null
		rm -rf "$w"
	]],
		opts
	)
	return true
end
