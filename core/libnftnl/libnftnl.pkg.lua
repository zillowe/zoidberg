local version = ZOI.VERSION or "1.3.2"
local sha512 = "ee60231f25c51ce45a8117e5a255265964ed024184c6b5ff4a883e6bbab6b0a66a73b6ca31be1c7055d778c5e7d780f483437eb9d27028dd9fcb6cc69af676ca"
-- Release signing key (Netfilter Core Team), matches Arch's validpgpkeys.
local signing_key = "8C5F7146A1757A65E2422A94D70D1A666ACF2B21"

metadata({
	name = "libnftnl",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Netfilter library providing interface to the nf_tables subsystem",
	website = "https://www.netfilter.org/projects/libnftnl/",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Netfilter Project",
		website = "https://www.netfilter.org",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libnftnl.so.11" },
		hints = { dnf = "libnftnl", pacman = "libnftnl" },
	},
	tags = { "c", "library", "netfilter", "networking" },
	sources = {
		{
			url = "https://www.netfilter.org/projects/libnftnl/files/libnftnl-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/libmnl",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libmnl",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	cmd(
		[[
		cd "libnftnl-$VER"
		./configure --prefix=/usr --disable-static
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd([[make -C "libnftnl-$VER" DESTDIR="$ROOT" install]], opts)
	zlicense("libnftnl-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libnftnl.so.11"
		test -e "$ROOT/usr/lib/libnftnl.so"
		test -f "$ROOT/usr/include/libnftnl/table.h"
		test -f "$ROOT/usr/lib/pkgconfig/libnftnl.pc"
		nm -D --defined-only "$ROOT/usr/lib/libnftnl.so.11" | grep -qw nftnl_table_alloc
	]],
		opts
	)
	return true
end
