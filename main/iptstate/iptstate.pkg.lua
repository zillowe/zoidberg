local version = ZOI.VERSION or "2.3.0"
local sh = REQUIRE("sh")
-- GitHub's archive of the v2.3.0 tag; the hash matches Fedora's sources
-- file and Alpine Linux's APKBUILD (sha512). Arch Linux is still at
-- 2.2.7, whose signed release tarball upstream no longer publishes for
-- 2.3.0, so this archive is pinned by hash.
local sha512 =
	"355f48f45965ed7bf79a59249c20505c96ec51a06711cf9df02b5a32dcf4bfd5e90d2aa97c08ee9b19ae738583b4d16094050a469bece295910926253eb6acc7"

-- IP Tables State: a top-like view of the netfilter connection-tracking
-- table (libnetfilter_conntrack, ncurses), as Arch Linux builds it. It
-- reads the table through netlink, which needs root (CAP_NET_ADMIN).

metadata({
	name = "iptstate",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Top-like interface to the netfilter connection-tracking table",
	website = "https://www.phildev.net/iptstate/",
	git = "https://github.com/jaymzh/iptstate",
	license = "Zlib",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Phil Dibowitz",
		website = "https://www.phildev.net/iptstate/",
	},
	bins = { "iptstate" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "iptstate" },
		hints = { dnf = "iptstate", pacman = "iptstate", apt = "iptstate" },
	},
	tags = { "c++", "cli", "networking", "firewall", "netfilter" },
	sources = {
		{
			url = "https://github.com/jaymzh/iptstate/archive/v" .. version .. ".tar.gz",
			name = "iptstate-" .. version .. ".tar.gz",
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
					"zoi:@core/libnetfilter_conntrack",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/libnetfilter_conntrack",
			"zoi:@core/ncurses",
		},
	},
})

local src = "iptstate-" .. version

function build()
	sh.run([[make -C "$SRC" -j"$(nproc)"]], { SRC = src })
end

function package()
	sh.run([[make -C "$SRC" install SBIN="$ROOT/usr/bin" MAN="$ROOT/usr/share/man"]], { SRC = src })
	zlicense(src .. "/LICENSE")
	zdoc(src .. "/README.md")
end

function test()
	-- Upstream has no tests, and reading the table needs root: the staged
	-- program's help, its manual page and its libraries.
	sh.run([[
		I="$ROOT/usr/bin/iptstate"
		"$I" --help | grep -q -- '--sort'
		readelf -d "$I" | grep -q 'libnetfilter_conntrack'
		readelf -d "$I" | grep -q 'libncurses'
		ls "$ROOT"/usr/share/man/man8/iptstate.8* >/dev/null
	]])
	return true
end
