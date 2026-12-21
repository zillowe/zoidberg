local version = ZOI.VERSION or "2.7.10"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512), and the tarball is checked against its signature, made with
-- the OpenVPN security list's key that Arch Linux lists (Arch builds the
-- signed git tag; its other key, Gert Doering's, has only SHA-1 bindings,
-- which Zoi's signature policy rejects, and signs tags, not tarballs).
local sha512 =
	"be18e178838456add01bc25b7dc80f88cedbb1abfee83a735d5cc7ceef28e1ca202dd53b353a3a4f89aead30745e65ebf41e8ed3304af763e672a10c53de901f"
-- OpenVPN - Security Mailing List (listed by Arch Linux).
local signing_keys = { "F554A3687412CFFEBDEFE0A312F5F7B42F2B01E7" }

-- OpenVPN, the SSL/TLS VPN daemon and client, as Arch Linux builds it:
-- OpenSSL, LZ4 and LZO compression, PKCS#11 tokens (pkcs11-helper), the
-- kernel's data channel offload (DCO, through libnl), plugins (the PAM
-- authentication and down-root plugins), systemd units and
-- notification, and x509 alternative user names. As Arch Linux, the
-- openvpn user comes from a sysusers file and the client/server
-- configuration and runtime directories from a tmpfiles file (files/),
-- and the sample configurations and contrib scripts go to
-- /usr/share/openvpn. The release tarball carries the prebuilt manual
-- page (Arch's git build makes it with docutils). Upstream's unit tests
-- run in test(). NetworkManager's OpenVPN plugin
-- (@main/networkmanager-openvpn) drives it.

metadata({
	name = "openvpn",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "An easy-to-use, robust and highly configurable VPN (Virtual Private Network)",
	website = "https://openvpn.net/community/",
	git = "https://github.com/OpenVPN/openvpn",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "OpenVPN Inc. and the OpenVPN contributors",
		website = "https://community.openvpn.net/",
	},
	bins = { "openvpn" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "openvpn" },
		hints = { dnf = "openvpn", pacman = "openvpn", apt = "openvpn" },
	},
	tags = { "c", "vpn", "network", "daemon", "cli", "tls" },
	sources = {
		{
			url = "https://swupdate.openvpn.org/community/releases/openvpn-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/libcap-ng",
					"zoi:@core/libnl",
					"zoi:@core/lz4",
					"zoi:@core/lzo",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/pam",
					"zoi:@core/pkgconf",
					"zoi:@core/python/docutils",
					"zoi:@core/systemd",
					"zoi:@main/pkcs11-helper:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libcap-ng",
			"zoi:@core/libnl",
			"zoi:@core/lz4",
			"zoi:@core/lzo",
			"zoi:@core/openssl",
			"zoi:@core/systemd:libs",
			"zoi:@main/pkcs11-helper",
		},
		optional = {
			"zoi:@core/pam: authenticate via PAM",
		},
	},
})

local src = "openvpn-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sbindir=/usr/bin",
			"--libexecdir=/usr/lib",
			"--enable-dco",
			"--enable-pkcs11",
			"--enable-plugins",
			"--enable-systemd",
			"--enable-x509-alt-username",
		})
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	sh.run(
		[[
		install -Dm644 "$PKGLUADIR/files/openvpn.sysusers" "$ROOT/usr/lib/sysusers.d/openvpn.conf"
		install -Dm644 "$PKGLUADIR/files/openvpn.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/openvpn.conf"

		# As Arch Linux: the sample configurations and the contrib scripts.
		install -d "$ROOT/usr/share/openvpn"
		cp -r "$SRC/sample/sample-config-files" "$ROOT/usr/share/openvpn/examples"
		cp -r "$SRC/contrib" "$ROOT/usr/share/openvpn/contrib"
		find "$ROOT/usr/share/openvpn" -type f -exec chmod u+w,go-w {} +
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYRIGHT.GPL")
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then the staged program,
	-- plugins and systemd files.
	sh.run(
		[[
		make -C "$SRC" check
		# --version exits with the usage status.
		out="$("$ROOT/usr/bin/openvpn" --version || true)"
		echo "$out" | grep -q "OpenVPN $VER"
		echo "$out" | grep -q '\[DCO\]'
		echo "$out" | grep -q '\[PKCS11\]'
		readelf -d "$ROOT/usr/bin/openvpn" | grep -q 'libpkcs11-helper'
		readelf -d "$ROOT/usr/bin/openvpn" | grep -q 'libnl-genl-3'
		test -f "$ROOT/usr/lib/openvpn/plugins/openvpn-plugin-auth-pam.so"
		test -f "$ROOT/usr/lib/openvpn/plugins/openvpn-plugin-down-root.so"
		test -f "$ROOT/usr/lib/systemd/system/openvpn-client@.service"
		grep -q '^u! openvpn' "$ROOT/usr/lib/sysusers.d/openvpn.conf"
		test -f "$ROOT/usr/share/man/man8/openvpn.8"
		test -f "$ROOT/usr/include/openvpn-plugin.h"
		test -d "$ROOT/usr/share/openvpn/examples"
	]],
		{ SRC = src, VER = version }
	)
	return true
end
