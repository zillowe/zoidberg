local version = ZOI.VERSION or "10.5.3"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Hashed from the release (matches Arch Linux's sha256sums), which is also
-- checked against its signature.
local sha512 =
	"50e75346d3d101b56295eebe7fce13b2cba71f555673390b98ee09a221d93dfdb1270d304caa74662e11274b348423c0bb987a70575eede44b652d421795fb62"
-- Roy Marples, dhcpcd's author, who signs the releases (listed by Arch
-- Linux).
local signing_key = "A785ED2755955D9E93EA59F6597F97EA9AD45549"

-- A DHCP, IPv4LL, IPv6 router advertisement and DHCPv6 client (cloud-init
-- gets an address with it before the network is configured), as Arch Linux
-- builds it: privilege separation as the dhcpcd user, its state in
-- /var/lib/dhcpcd, Arch's units (dhcpcd on every interface, dhcpcd@IFACE on
-- one), sysusers and tmpfiles, and Arch's default of no IPv4 link-local
-- address when DHCP fails (RFC 3927). Rocky Linux leaves it to EPEL.

metadata({
	name = "dhcpcd",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "DHCP, IPv4LL, IPv6 router advertisement and DHCPv6 client",
	website = "https://roy.marples.name/projects/dhcpcd/",
	git = "https://github.com/NetworkConfiguration/dhcpcd",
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
	bins = { "dhcpcd" },
	backup = { "${usrroot}/etc/dhcpcd.conf" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "dhcpcd" },
		hints = { dnf = "dhcpcd", pacman = "dhcpcd", apt = "dhcpcd-base" },
	},
	tags = { "c", "daemon", "networking", "dhcp" },
	sources = {
		{
			url = "https://github.com/NetworkConfiguration/dhcpcd/releases/download/v" .. version .. "/dhcpcd-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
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
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
			"zoi:@core/openssl",
			"zoi:@core/systemd:libs",
		},
	},
})

local src = "dhcpcd-" .. version

function prepare()
	once.run("prepared", function()
		-- As Arch Linux: no IPv4 link-local address when DHCP fails.
		sh.run(
			[[printf '# Do not attempt to obtain an IPv4LL address if we failed to get one via DHCP. See RFC 3927.\nnoipv4ll\n' >> "$SRC/src/dhcpcd.conf"]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--dbdir=/var/lib/dhcpcd",
			"--libexecdir=/usr/lib/dhcpcd",
			"--privsepuser=dhcpcd",
			"--runstatedir=/run",
			"--sbindir=/usr/bin",
			"--sysconfdir=/etc",
		})
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	sh.run([[
		install -Dm644 "$PKGLUADIR/files/dhcpcd.service" -t "$ROOT/usr/lib/systemd/system"
		install -Dm644 "$PKGLUADIR/files/dhcpcd_.service" "$ROOT/usr/lib/systemd/system/dhcpcd@.service"
		install -Dm644 "$PKGLUADIR/files/dhcpcd.sysusers" "$ROOT/usr/lib/sysusers.d/dhcpcd.conf"
		install -Dm644 "$PKGLUADIR/files/dhcpcd.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/dhcpcd.conf"
	]])
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (as Arch Linux's check), and the staged program and
	-- configuration.
	sh.run(
		[[
		make -C "$SRC" test
		"$ROOT/usr/bin/dhcpcd" --version | grep -F "$VER"
		grep -qx 'noipv4ll' "$ROOT/etc/dhcpcd.conf"
	]],
		{ SRC = src, VER = version }
	)
	return true
end
