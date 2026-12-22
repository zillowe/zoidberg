local version = ZOI.VERSION or "0.5.3+git20231109"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream makes no releases since 0.5.3 and signs nothing; this is the
-- git snapshot Gentoo builds (its vpnc-0.5.3_p20240129, commit 64468ff of
-- 2023-11-09), as GitHub's API tarball, pinned by hash, which matches
-- Gentoo's Manifest (sha512). Arch Linux builds a later commit (20 commits
-- on, CI and build-rule changes and a less sensitive dead peer detection)
-- from git, with no published tarball hash.
local commit = "64468ffe6141c14a89f75c668b4095df74f1a3d6"
local sha512 =
	"28fb6009e0efa38f19336ab95ae318906e9040c30120473acb8f1514fc9d2e3dc6aff58d7fc8af7e85a3ab5431f8234cb0afd3b1a2db84520fb6997b16221fff"
-- vpnc-scripts, at the commit Arch Linux builds (and Gentoo, as its
-- vpnc-scripts-20250727): GitLab's archive, whose hash matches Gentoo's
-- Manifest (sha512).
local scripts_commit = "ce9e961bd0f6b867e1c7c35f78f6fb973f6ff101"
local scripts_sha512 =
	"65e34a34e1d0c5a9938cc6ac533eb7a19251b15d6d352d29bc53ade6c34efc537fc0a6df824e5a0862c3d71173582af7a77903bf895dae6f734e9a4276e4f7f1"

-- vpnc, the client for Cisco VPN concentrators (IPsec with XAUTH) and
-- Juniper/Netscreen, as Arch Linux builds it: hybrid authentication with
-- certificates (OpenSSL), Arch's default configuration and vpnc@ unit
-- (files/), the manual pages, and upstream's crypto test in test().
-- Split, as other distributions do, so that OpenConnect can use the
-- routing script without the vpnc client (Arch Linux ships both in vpnc):
--   main:   vpnc, vpnc-disconnect, pcf2vpnc and cisco-decrypt
--   script: /etc/vpnc/vpnc-script from vpnc-scripts, which sets up routes,
--           addresses and DNS (through resolvconf, at /usr/bin/resolvconf
--           as Arch Linux patches it) for vpnc and openconnect

metadata({
	name = "vpnc",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "VPN client for Cisco 3000 VPN Concentrators",
	website = "https://github.com/streambinder/vpnc",
	git = "https://github.com/streambinder/vpnc",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Maurice Massar, Davide Pucci and the vpnc contributors",
		website = "https://github.com/streambinder/vpnc",
	},
	sub_packages = { "main", "script" },
	main_subs = { "main" },
	sub_bins = {
		main = { "vpnc", "vpnc-disconnect", "pcf2vpnc", "cisco-decrypt" },
		script = {},
	},
	sub_backup = {
		main = { "${usrroot}/etc/vpnc/default.conf" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "vpnc" },
			hints = { dnf = "vpnc", pacman = "vpnc", apt = "vpnc" },
		},
		script = {
			files = { "/etc/vpnc/vpnc-script" },
			hints = { dnf = "vpnc-script", pacman = "vpnc", apt = "vpnc-scripts" },
		},
	},
	tags = { "c", "vpn", "ipsec", "cisco", "network", "cli" },
	sources = {
		{
			url = "https://api.github.com/repos/streambinder/vpnc/tarball/" .. commit,
			name = "vpnc-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://gitlab.com/openconnect/vpnc-scripts/-/archive/"
				.. scripts_commit
				.. "/vpnc-scripts-"
				.. scripts_commit
				.. ".tar.gz",
			sha512 = scripts_sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/libgcrypt",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libgcrypt",
					"zoi:@core/openssl",
					-- pcf2vpnc
					"zoi:@core/perl",
					"zoi:@main/vpnc:script",
				},
			},
			script = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/iproute2",
					"zoi:@core/which",
				},
				optional = {
					"zoi:@main/openresolv: let the script manage resolv.conf",
				},
			},
		},
	},
})

local scripts = "vpnc-scripts-" .. scripts_commit
local script_files = { "etc/vpnc/vpnc-script" }

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			# GitHub's API tarball unpacks to streambinder-vpnc-<short commit>.
			mv streambinder-vpnc-* vpnc
			cd vpnc

			# As Arch Linux: hybrid (certificate) support with OpenSSL,
			# resolvconf in /usr/bin, and Arch's default configuration.
			sed -i 's|^#OPENSSL|OPENSSL|g' Makefile
			sed -i 's|/sbin/resolvconf|/usr/bin/resolvconf|g' "../$SCRIPTS/vpnc-script"
			cp "$PKGLUADIR/files/vpnc.conf" src/vpnc.conf
			cp "$PKGLUADIR/files/vpnc@.service" src/vpnc@.service
		]],
			{ SCRIPTS = scripts }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run([[make -C vpnc PREFIX=/usr]])
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run(
		[[
		install -d "$ROOT/usr/share/doc/vpnc"
		make -C vpnc DESTDIR="$ROOT" PREFIX=/usr SBINDIR=/usr/bin install
		install -Dm755 "$SCRIPTS/vpnc-script" -t "$ROOT/etc/vpnc"
		install -Dm644 vpnc/.github/README.md -t "$ROOT/usr/share/doc/vpnc"
		# The license goes through zlicense().
		rm -r "$ROOT/usr/share/licenses"
	]],
		{ SCRIPTS = scripts }
	)
	if sub == "main" then
		files.remove(script_files)
	elseif sub == "script" then
		files.keep(script_files)
	end

	zlicense("vpnc/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's crypto test (as Arch Linux's check()), then the staged
		-- programs.
		main = [[
			make -C vpnc PREFIX=/usr test
			out="$("$ROOT/usr/bin/vpnc" --version 2>&1 || true)"
			echo "$out" | grep -q 'vpnc version 0\.5\.3'
			out="$("$ROOT/usr/bin/vpnc" --long-help 2>&1 || true)"
			echo "$out" | grep -q 'IKE Authmode'
			readelf -d "$ROOT/usr/bin/vpnc" | grep -q 'libcrypto'
			test -f "$ROOT/usr/share/man/man8/vpnc.8"
			test -f "$ROOT/usr/lib/systemd/system/vpnc@.service"
			test -f "$ROOT/etc/vpnc/default.conf"
			test ! -e "$ROOT/etc/vpnc/vpnc-script"
		]],
		script = [[
			test -x "$ROOT/etc/vpnc/vpnc-script"
			sh -n "$ROOT/etc/vpnc/vpnc-script"
			grep -q '/usr/bin/resolvconf' "$ROOT/etc/vpnc/vpnc-script"
		]],
	}
	sh.run(checks[sub])
	return true
end
