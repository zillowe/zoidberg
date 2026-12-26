local version = ZOI.VERSION or "5.4.2"
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512), and the tarball is checked against its signature, made with
-- the Libreswan signing key upstream publishes (and Fedora checks).
local sha512 =
	"0090c87e02c8c230424fe4265165374e575d537f9f2624ffb299c4ee0da9f2b0ac09b653b8b472cba9873d02d3c40f95dd156c44bc6678b4f135c6fcdfba76bc"
-- Libreswan (Signing Key), https://download.libreswan.org/LIBRESWAN-OpenPGP-KEY.txt
local signing_keys = { "907E790F25C1E8E561CD73B585FF4B43B30FC6F9" }

-- Libreswan, the IKEv1/IKEv2 IPsec daemon (pluto) and its ipsec tools,
-- built as Arch Linux's (AUR) libreswan: NSS crypto, libcap-ng, libcurl
-- CRL fetching, PAM XAUTH, systemd, with DNSSEC, labeled IPsec, the leak
-- detective and the insecure MODP-1024 group (broken in 5.4) off, and the
-- manual pages (xmlto). As Arch, ICMP redirects are disabled through a
-- sysctl.d file. Pluto's runtime and NSS database directories come from
-- a tmpfiles file (files/; Arch packages /var/lib/ipsec/nss itself).
-- Libreswan and strongSwan both install ipsec and /etc/ipsec.conf, so
-- they conflict. NetworkManager's Libreswan plugin
-- (@core/networkmanager/libreswan) drives it. Upstream's tests need
-- network namespaces and root (test() checks the staged tools).

metadata({
	name = "libreswan",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "IPsec implementation with IKEv1 and IKEv2 keying protocols",
	website = "https://libreswan.org/",
	git = "https://github.com/libreswan/libreswan",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Libreswan Project",
		website = "https://libreswan.org/",
	},
	bins = { "ipsec" },
	conflicts = { "strongswan" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "ipsec" },
		hints = { dnf = "libreswan", pacman = "libreswan", apt = "libreswan" },
	},
	backup = {
		"${usrroot}/etc/ipsec.conf",
		"${usrroot}/etc/ipsec.secrets",
		"${usrroot}/etc/pam.d/pluto",
	},
	tags = { "c", "vpn", "ipsec", "ikev2", "network", "daemon" },
	sources = {
		{
			url = "https://download.libreswan.org/libreswan-" .. version .. ".tar.gz",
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
					"zoi:@core/bison",
					"zoi:@core/curl",
					"zoi:@core/docbook/xsl",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/libcap-ng",
					"zoi:@core/libevent",
					"zoi:@core/libxcrypt",
					"zoi:@core/make",
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@core/pam",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@core/xmlto",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/curl",
			"zoi:@core/glibc",
			"zoi:@core/inetutils",
			"zoi:@core/iproute2",
			"zoi:@core/libcap-ng",
			"zoi:@core/libevent",
			"zoi:@core/libxcrypt",
			"zoi:@core/nspr",
			"zoi:@core/nss",
			"zoi:@core/pam",
			"zoi:@core/systemd",
			"zoi:@core/systemd:libs",
		},
		optional = {
			"zoi:@core/networkmanager/libreswan: NetworkManager support",
			"zoi:@core/networkmanager/l2tp: L2TP support for NetworkManager using libreswan for IPsec",
		},
	},
})

service({
	units = {
		systemd = { "ipsec.service" },
	},
})

local src = "libreswan-" .. version
-- Arch Linux's (AUR) make variables.
local make_args = {
	"LIBEXECDIR=/usr/lib/ipsec",
	"MANDIR=/usr/share/man",
	"SBINDIR=/usr/bin",
	"PREFIX=/usr",
	"USE_DNSSEC=false",
	"USE_LABELED_IPSEC=false",
	"USE_LIBCAP_NG=true",
	-- The insecure MODP-1024 group, broken in 5.4
	-- (https://github.com/libreswan/libreswan/issues/2980).
	"USE_DH2=false",
	"USE_LEAK_DETECTIVE=false",
	"USE_XAUTH=true",
}

function build()
	sh.run(
		[[
		cd "$SRC"
		CFLAGS="${CFLAGS:-} -Wp,-w" make -j"$(nproc)" ]] .. sh.words(make_args) .. [[ programs
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		cd "$SRC"
		make -j1 DESTDIR="$ROOT/" ]] .. sh.words(make_args) .. [[ install
		rm -rf "$ROOT/var" "$ROOT/run"
		install -Dm644 "$PKGLUADIR/files/libreswan.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/libreswan.conf"

		# As Arch Linux: no ICMP redirects, and the values to revert to.
		install -d "$ROOT/usr/lib/sysctl.d" "$ROOT/usr/lib/libreswan"
		printf '%s\n' 'net.ipv4.conf.default.accept_redirects = 0' \
			'net.ipv4.conf.default.send_redirects = 0' \
			> "$ROOT/usr/lib/sysctl.d/libreswan-icmp-redirects.conf"
		sed -e 's: = 0: = 1:g' "$ROOT/usr/lib/sysctl.d/libreswan-icmp-redirects.conf" \
			> "$ROOT/usr/lib/libreswan/icmp-redirects.conf.revert"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zlicense(src .. "/LICENSE")
end

function test()
	sh.run(
		[[
		"$ROOT/usr/bin/ipsec" --version | grep -q "$VER"
		test -x "$ROOT/usr/lib/ipsec/pluto"
		readelf -d "$ROOT/usr/lib/ipsec/pluto" | grep -q 'libnss3'
		readelf -d "$ROOT/usr/lib/ipsec/pluto" | grep -q 'libcap-ng'
		test -f "$ROOT/usr/lib/systemd/system/ipsec.service"
		test -f "$ROOT/usr/share/man/man8/ipsec.8"
		test -f "$ROOT/etc/pam.d/pluto"
		test -f "$ROOT/usr/lib/tmpfiles.d/libreswan.conf"
	]],
		{ VER = version }
	)
	return true
end
