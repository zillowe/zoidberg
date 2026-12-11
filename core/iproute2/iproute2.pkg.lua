local version = ZOI.VERSION or "7.3.0"
local sha512 = "1a8d1cdb16514348c9fcfd8f8ff753e258d3344a1810cd4c632f666397bff0cdbe3b9a96b519a50f4e7e9f1bd70e00d6af1a00f9a78a9ff0cc8739d76c3fea92"
-- Release signing key (Stephen Hemminger), matching Arch Linux's validpgpkeys.
local signing_key = "9F6FC345B05BE7E766B83C8F80A77F6095CDE47E"

metadata({
	name = "iproute2",
	repo = "core",
	version = version,
	revision = "6",
	debug = { sub_package = true },
	description = "IP Routing Utilities (ip, tc, ss, bridge, devlink)",
	website = "https://wiki.linuxfoundation.org/networking/iproute2",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Stephen Hemminger and others",
		website = "https://git.kernel.org/pub/scm/network/iproute2/iproute2.git",
	},
	bins = {
		"bridge",
		"ctstat",
		"dcb",
		"devlink",
		"genl",
		"ifstat",
		"ip",
		"lnstat",
		"nstat",
		"rdma",
		"routel",
		"rtacct",
		"rtmon",
		"rtstat",
		"ss",
		"tc",
		"tipc",
		"vdpa",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "ip" },
		hints = { dnf = "iproute", pacman = "iproute2" },
	},
	backup = {
		"${usrroot}/etc/iproute2/bpf_pinning",
		"${usrroot}/etc/iproute2/ematch_map",
		"${usrroot}/etc/iproute2/group",
		"${usrroot}/etc/iproute2/nl_protos",
		"${usrroot}/etc/iproute2/rt_dsfield",
		"${usrroot}/etc/iproute2/rt_protos",
		"${usrroot}/etc/iproute2/rt_realms",
		"${usrroot}/etc/iproute2/rt_scopes",
		"${usrroot}/etc/iproute2/rt_tables",
	},
	tags = { "c", "cli", "networking" },
	sources = {
		{
			url = {
				"https://www.kernel.org/pub/linux/utils/net/iproute2/iproute2-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/pub/linux/utils/net/iproute2/iproute2-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sig = {
				"https://www.kernel.org/pub/linux/utils/net/iproute2/iproute2-" .. version .. ".tar.sign",
				"https://mirrors.kernel.org/pub/linux/utils/net/iproute2/iproute2-" .. version .. ".tar.sign",
			},
			sig_decompressed = true,
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bison",
					"zoi:@core/patch",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/iptables",
					"zoi:@core/libbpf",
					"zoi:@core/libcap",
					"zoi:@core/elfutils:libelf",
					"zoi:@core/libmnl",
					"zoi:@core/libtirpc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/elfutils:libelf",
			"zoi:@core/glibc",
			"zoi:@core/iptables",
			"zoi:@core/libbpf",
			"zoi:@core/libcap",
			"zoi:@core/libmnl",
			"zoi:@core/libtirpc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	cmd(
		[[
		cd "iproute2-$VER"
		patch -Np1 -i "$PKGLUADIR/patches/0001-make-iproute2-fhs-compliant.patch"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "iproute2-$VER"
		./configure --color auto
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		mkdir -p "$ROOT"/usr/bin "$ROOT"/usr/lib "$ROOT"/etc/iproute2
		make -C "iproute2-$VER" DESTDIR="$ROOT" SBINDIR="/usr/bin" install
	]],
		opts
	)

	zlicense("iproute2-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/ip" -V
	]],
		{ check = true }
	)
	return true
end
