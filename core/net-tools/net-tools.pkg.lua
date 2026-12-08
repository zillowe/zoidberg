local version = ZOI.VERSION or "2.10"
local sha512 = "aa8f631772da6c16b165065fc5929a206504f2dce19e74a4ffc680f09b40f3a9180bd4bbeaac67e0b32693358b01383bae4fbfcb6061180c130e9e0801d536bf"
-- Upstream publishes no signatures; the release is pinned by hash, which
-- Gentoo's Manifest and Alpine's APKBUILD both list.

metadata({
	name = "net-tools",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Configuration tools for Linux networking",
	website = "http://net-tools.sourceforge.net/",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The net-tools contributors",
		website = "https://github.com/ecki/net-tools",
	},
	bins = {
		"arp",
		"ifconfig",
		"ipmaddr",
		"iptunnel",
		"mii-tool",
		"nameif",
		"netstat",
		"plipconfig",
		"rarp",
		"route",
		"slattach",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "arp" },
		hints = { dnf = "net-tools", pacman = "net-tools" },
	},
	tags = { "c", "cli", "networking" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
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
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://downloads.sourceforge.net/project/net-tools/net-tools-$VER.tar.xz" \
			-o "net-tools-$VER.tar.xz"
		echo "$SHA512  net-tools-$VER.tar.xz" | sha512sum -c -
		tar -xf "net-tools-$VER.tar.xz"
	]],
		opts
	)
end

function build()
	-- As Arch Linux's PKGBUILD: the default configuration (every question
	-- answered with its default) and a serial make.
	cmd(
		[[
		cd "net-tools-$VER"
		# Linux 7.3 removed the ROSE and NET/ROM packet radio protocols and
		# their headers (linux/rose.h, linux/netrom.h), so their support,
		# on by default, no longer builds; Arch Linux's package predates
		# this. Default them to off.
		sed -i -E 's/^(bool .* HAVE_(AF|HW)(ROSE|NETROM)) y$/\1 n/' config.in
		grep -E 'HAVE_(AF|HW)(ROSE|NETROM) n$' config.in | wc -l | grep -qx 4
		export BINDIR=/usr/bin SBINDIR=/usr/bin
		yes "" | make -j1
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "net-tools-$VER"
		export BINDIR=/usr/bin SBINDIR=/usr/bin
		make -j1 DESTDIR="$ROOT" install

		# As Arch Linux: nisdomainname and ypdomainname belong to yp-tools,
		# hostname, dnsdomainname and domainname to inetutils.
		rm "$ROOT"/usr/bin/nisdomainname "$ROOT"/usr/bin/ypdomainname
		rm "$ROOT"/usr/bin/hostname "$ROOT"/usr/bin/dnsdomainname "$ROOT"/usr/bin/domainname
		rm -r "$ROOT/usr/share/man/man1"
	]],
		opts
	)

	zlicense("net-tools-" .. version .. "/COPYING")
end

function test()
	-- netstat -V exits with status 5 by design; check its output instead.
	cmd([["$ROOT/usr/bin/netstat" -V | grep -q "net-tools $VER"]], opts)
	return true
end
