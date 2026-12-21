local version = ZOI.VERSION or "1.24.2"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.24.2 tag; the hash matches Fedora's sources
-- file (sha512). Upstream signs nothing; Arch Linux builds 1.24.1 from
-- git, with no published tarball hash.
local sha512 =
	"121c2570912331c860852b407b8f7879bfa3481d480618334ecabbffeed748d384f2ec64f4ec0f5699e2593b8e4f240b33d0d1592509a5e26ae32af79e38ae81"

-- openfortivpn, the client for Fortinet's PPP+TLS VPN, as Arch Linux
-- builds it: OpenSSL, pppd (2.5 or later) and systemd notification, with
-- DNS handed to resolvconf. The pppd and resolvconf paths are given to
-- configure instead of being looked up on the build host (Arch Linux has
-- both installed when it builds). resolvconf comes from
-- @main/openresolv or systemd's resolvconf sub-package
-- (@core/systemd:resolvconf); without one, openfortivpn writes
-- /etc/resolv.conf itself. NetworkManager's Fortinet SSL VPN plugin
-- (@main/networkmanager-fortisslvpn) drives it. Upstream has no test
-- suite.

metadata({
	name = "openfortivpn",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "An open implementation of Fortinet's proprietary PPP+SSL VPN solution",
	website = "https://github.com/adrienverge/openfortivpn",
	git = "https://github.com/adrienverge/openfortivpn",
	license = "GPL-3.0-only WITH openvpn-openssl-exception",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Adrien Vergé and the openfortivpn contributors",
		website = "https://github.com/adrienverge/openfortivpn",
	},
	bins = { "openfortivpn" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "openfortivpn" },
		hints = { dnf = "openfortivpn", pacman = "openfortivpn", apt = "openfortivpn" },
	},
	backup = { "${usrroot}/etc/openfortivpn/config" },
	tags = { "c", "vpn", "fortinet", "network", "cli" },
	sources = {
		{
			url = "https://github.com/adrienverge/openfortivpn/archive/v" .. version .. ".tar.gz",
			name = "openfortivpn-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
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
			"zoi:@core/glibc",
			"zoi:@core/openssl",
			"zoi:@core/ppp",
			"zoi:@core/systemd:libs",
		},
		optional = {
			"zoi:@main/openresolv: hand the VPN's DNS servers to resolvconf",
		},
	},
})

local src = "openfortivpn-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -fiv]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--with-pppd=/usr/bin/pppd",
			"--with-resolvconf=/usr/bin/resolvconf",
		})
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/LICENSE.OpenSSL")
end

function test()
	sh.run(
		[[
		"$ROOT/usr/bin/openfortivpn" --version | grep -qF "$VER"
		readelf -d "$ROOT/usr/bin/openfortivpn" | grep -q 'libssl'
		readelf -d "$ROOT/usr/bin/openfortivpn" | grep -q 'libsystemd'
		strings "$ROOT/usr/bin/openfortivpn" | grep -q '^/usr/bin/pppd'
		strings "$ROOT/usr/bin/openfortivpn" | grep -q '^/usr/bin/resolvconf'
		test -f "$ROOT/etc/openfortivpn/config"
		test -f "$ROOT/usr/share/man/man1/openfortivpn.1"
		test -f "$ROOT/usr/lib/systemd/system/openfortivpn@.service"
	]],
		{ VER = version }
	)
	return true
end
