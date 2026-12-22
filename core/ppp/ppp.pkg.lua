local version = ZOI.VERSION or "2.5.5"
local sha512 = "591fec61a69ce129eb3492e027a96b6d6ffc87930827e1667df12bfd79d41adc02be78dd757081ab9d55cf8db4218042e8a8d6d46d76a02581ff4c827ffb398a"
-- Arch Linux builds the signed v2.5.5 git tag; this is upstream's release
-- tarball of the same version from samba.org, pinned by hash, which matches
-- Gentoo's Manifest and Alpine's APKBUILD (sha512) for that file. Upstream
-- signs it (ppp-2.5.5.tar.gz.asc) with Paul Mackerras's signing subkey
-- BF454B7D76B69BD78AB9A4699D9AEA772C63719F, one of those Arch Linux lists,
-- but his key (DE8E01561D8276A4DBFAEFCC040F1D49EC9DBB8C) has only SHA-1
-- self-signatures, which Zoi's signature policy (Sequoia's standard
-- policy) rejects, so the signature is not verified.

metadata({
	name = "ppp",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A daemon which implements the Point-to-Point Protocol for dial-up networking",
	website = "https://www.samba.org/ppp/",
	git = "https://github.com/ppp-project/ppp",
	license = "GPL-2.0-or-later AND BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Paul Mackerras and the ppp contributors",
		website = "https://github.com/ppp-project/ppp",
	},
	bins = {
		"chat",
		"lcp_rtt_dump",
		"lcp_rtt_exporter",
		"plog",
		"poff",
		"pon",
		"pppd",
		"pppdump",
		"pppoe-discovery",
		"pppstats",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "pppd" },
		hints = { dnf = "ppp", pacman = "ppp" },
	},
	-- As Arch Linux, without chap-secrets and pap-secrets, which ppp only
	-- installs as examples.
	backup = {
		"${usrroot}/etc/ppp/ip-down",
		"${usrroot}/etc/ppp/ip-down.d/00-dns.sh",
		"${usrroot}/etc/ppp/ip-up",
		"${usrroot}/etc/ppp/ip-up.d/00-dns.sh",
		"${usrroot}/etc/ppp/ipv6-down",
		"${usrroot}/etc/ppp/ipv6-up",
		"${usrroot}/etc/ppp/ipv6-up.d/00-iface-config.sh",
		"${usrroot}/etc/ppp/options",
	},
	tags = { "c", "daemon", "ppp", "networking" },
	sources = {
		{
			url = "https://download.samba.org/pub/ppp/ppp-" .. version .. ".tar.gz",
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
					"zoi:@core/libpcap",
					"zoi:@core/libxcrypt",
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
			"zoi:@core/libpcap",
			"zoi:@core/libxcrypt",
			"zoi:@core/openssl",
			-- --enable-systemd links pppd with libsystemd (sd_notify), which
			-- Arch Linux's depends leave implicit.
			"zoi:@core/systemd:libs",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	cmd(
		[[
		cd "ppp-$VER"
		autoreconf -i
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD. Arch's check() also runs
	-- `make check-integration`, which needs root and kernel PPP support,
	-- so only the unit tests run, in test().
	cmd(
		[[
		cd "ppp-$VER"
		./configure --prefix=/usr --sbindir=/usr/bin --sysconfdir=/etc --runstatedir=/run \
			--enable-systemd --enable-cbcp --enable-multilink
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "ppp-$VER"
		make DESTDIR="$ROOT" install

		files="$PKGLUADIR/files"
		install -Dm644 "$files/options" -t "$ROOT/etc/ppp/"
		install -Dm755 "$files/ip-up" "$files/ip-down" -t "$ROOT/etc/ppp/"
		install -Dm755 "$files/ip-up.d.dns.sh" "$ROOT/etc/ppp/ip-up.d/00-dns.sh"
		install -Dm755 "$files/ip-down.d.dns.sh" "$ROOT/etc/ppp/ip-down.d/00-dns.sh"
		install -Dm755 "$files/ipv6-up" "$files/ipv6-down" -t "$ROOT/etc/ppp/"
		install -dm755 "$ROOT/etc/ppp/ipv6-up.d"
		install -dm755 "$ROOT/etc/ppp/ipv6-down.d"
		install -m755 "$files/ipv6-up.d.iface-config.sh" "$ROOT/etc/ppp/ipv6-up.d/00-iface-config.sh"

		install -Dm755 scripts/pon scripts/poff scripts/plog \
			scripts/lcp_rtt_dump scripts/lcp_rtt_exporter -t "$ROOT/usr/bin/"
		install -Dm644 scripts/pon.1 -t "$ROOT/usr/share/man/man1/"
		install -dm755 "$ROOT/etc/ppp/peers"
		chmod 0755 "$ROOT"/usr/lib/pppd/"$VER"/*.so

		install -Dm644 "$files/ppp.systemd" "$ROOT/usr/lib/systemd/system/ppp@.service"
	]],
		opts
	)

	local src = "ppp-" .. version
	zlicense(src .. "/LICENSE.BSD")
	zlicense(src .. "/LICENSE.GPL-2")
end

function test()
	-- Upstream's unit tests (moved here from build()); Arch Linux's
	-- integration tests need root and kernel PPP support. Then the staged
	-- pppd and its plugins.
	cmd(
		[[
		make -C "ppp-$VER" check
		"$ROOT/usr/bin/pppd" --version 2>&1 | grep -qF "$VER"
		for p in pppoe.so pppol2tp.so radius.so; do
			test -f "$ROOT/usr/lib/pppd/$VER/$p"
		done
		test -f "$ROOT/usr/include/pppd/pppd.h"
		test -f "$ROOT/usr/lib/systemd/system/ppp@.service"
	]],
		opts
	)
	return true
end
