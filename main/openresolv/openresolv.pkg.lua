local version = ZOI.VERSION or "3.17.4"
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file and
-- Gentoo's Manifest (sha512), and the tarball is checked against its
-- signature, made with Roy Marples's key, the one Arch Linux lists (Arch
-- builds the signed git tag).
local sha512 =
	"7a2ee73551509250ace0d526b001d67f8a35da33a1a63ce1e3c01bb319a37d41204f72263e491549637ab89fcc23371132551f1ec6e42e84d61fc069699ce075"
-- Roy Marples (listed by Arch Linux).
local signing_keys = { "A785ED2755955D9E93EA59F6597F97EA9AD45549" }

-- openresolv, an implementation of resolvconf, the framework through
-- which NetworkManager, dhcpcd, OpenVPN, vpnc and the other VPN clients
-- hand their DNS servers to /etc/resolv.conf (or to dnsmasq, unbound,
-- named, pdnsd, PowerDNS Recursor or systemd-resolved, through its
-- subscribers), installed as Arch Linux installs it. It conflicts with
-- systemd's resolvconf (@core/systemd:resolvconf), which installs the
-- same command for systemd-resolved. Upstream has no test suite.

metadata({
	name = "openresolv",
	repo = "main",
	version = version,
	revision = "1",
	description = "resolv.conf management framework (resolvconf)",
	website = "https://roy.marples.name/projects/openresolv",
	git = "https://github.com/NetworkConfiguration/openresolv",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Roy Marples",
		website = "https://roy.marples.name/",
	},
	bins = { "resolvconf" },
	conflicts = { "systemd:resolvconf" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "resolvconf" },
		hints = { dnf = "openresolv", pacman = "openresolv", apt = "openresolv" },
	},
	backup = { "${usrroot}/etc/resolvconf.conf" },
	tags = { "shell", "dns", "network", "resolvconf" },
	sources = {
		{
			url = "https://github.com/NetworkConfiguration/openresolv/releases/download/v"
				.. version
				.. "/openresolv-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
		},
	},
})

local src = "openresolv-" .. version

function build()
	sh.run(
		[[
		cd "$SRC"
		./configure --prefix=/usr --sysconfdir=/etc \
			--libexecdir=/usr/lib/resolvconf --sbindir=/usr/bin
		make
	]],
		{ SRC = src }
	)
end

function package()
	sh.run([[make -C "$SRC" DESTDIR="$ROOT" install]], { SRC = src })
	zlicense(src .. "/LICENSE")
end

function test()
	sh.run(
		[[
		"$ROOT/usr/bin/resolvconf" --version | grep -qF "$VER"
		grep -q '/usr/lib/resolvconf' "$ROOT/usr/bin/resolvconf"
		for s in libc dnsmasq unbound systemd-resolved; do
			test -f "$ROOT/usr/lib/resolvconf/$s"
		done
		test -f "$ROOT/etc/resolvconf.conf"
		test -f "$ROOT/usr/share/man/man8/resolvconf.8"
	]],
		{ VER = version }
	)
	return true
end
