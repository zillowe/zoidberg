local version = ZOI.VERSION or "2.93"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Hashed from the release, which is also checked against its signature.
local sha512 =
	"ee442c634c54f103e034ee5259f1802895f9e9d172891f14c644e260519da73f5dd6f28b75cb84c0b1cc5f9ec464ba8f40c87095fa96719cb0df831eae0887ee"
-- Simon Kelley, dnsmasq's author, who signs the releases (listed by Arch
-- Linux and Rocky Linux).
local signing_key = "D6EACBD6EE46B834248D111215CDDA6AE19135A2"

-- A lightweight DNS forwarder and DHCP, TFTP and PXE server (mkparlex serve
-- boots machines over the network with it), as Arch Linux builds it:
-- connection tracking, D-Bus, DNSSEC, IDN and nftables sets, translations,
-- Arch's unit and its fix for a race in TCP handling (patches/), with Rocky
-- Linux's defaults (its own dnsmasq user, leases in /var/lib/dnsmasq, the
-- pid file in /run). Split as Rocky splits it:
--   main:  dnsmasq, its configuration, unit and DNSSEC trust anchors
--   utils: dhcp_release, dhcp_release6 and dhcp_lease_time, which release
--          and query leases (Rocky's dnsmasq-utils)
-- Rocky's CVE patches for 2.90 are backports from 2.93.

metadata({
	name = "dnsmasq",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Lightweight DNS forwarder and DHCP, TFTP and PXE server",
	website = "https://thekelleys.org.uk/dnsmasq/doc.html",
	git = "https://thekelleys.org.uk/git/dnsmasq.git",
	license = "GPL-2.0-only OR GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Simon Kelley",
		website = "https://thekelleys.org.uk/dnsmasq/doc.html",
	},
	sub_packages = { "main", "utils" },
	main_subs = { "main" },
	sub_bins = {
		main = { "dnsmasq" },
		utils = { "dhcp_lease_time", "dhcp_release", "dhcp_release6" },
	},
	sub_backup = {
		main = { "${usrroot}/etc/dnsmasq.conf" },
		utils = {},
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
			commands = { "dnsmasq" },
			hints = { dnf = "dnsmasq", pacman = "dnsmasq", apt = "dnsmasq-base" },
		},
	},
	tags = { "c", "daemon", "networking", "dns", "dhcp", "tftp" },
	sources = {
		{
			url = "https://thekelleys.org.uk/dnsmasq/dnsmasq-" .. version .. ".tar.xz",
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
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gmp",
					"zoi:@core/libidn2",
					"zoi:@core/libnetfilter_conntrack",
					"zoi:@core/make",
					"zoi:@core/nettle",
					"zoi:@core/nftables",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/glibc",
					"zoi:@core/gmp",
					"zoi:@core/libidn2",
					"zoi:@core/libnetfilter_conntrack",
					"zoi:@core/nettle",
					"zoi:@core/nftables",
				},
			},
			utils = {
				required = {
					"zoi:@core/glibc",
				},
			},
		},
	},
})

local src = "dnsmasq-" .. version
-- Arch Linux's features.
local copts = "-DHAVE_CONNTRACK -DHAVE_DBUS -DHAVE_DNSSEC -DHAVE_LIBIDN2 -DHAVE_NFTSET"

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -Np1 -i "$p"
			done
			# As Rocky Linux: leases in /var/lib/dnsmasq, the pid file in
			# /run, and the daemon's own user.
			for f in dnsmasq.conf.example man/dnsmasq.8 man/es/dnsmasq.8 src/config.h; do
				sed -i 's|/var/lib/misc/dnsmasq.leases|/var/lib/dnsmasq/dnsmasq.leases|g' "$f"
			done
			sed -i -e 's|#define CHUSER "nobody"|#define CHUSER "dnsmasq"|' \
				-e 's|#define CHGRP "dip"|#define CHGRP "dnsmasq"|' \
				-e 's|\(#\s*define RUNFILE\) "/var/run/dnsmasq.pid"|\1 "/run/dnsmasq.pid"|' src/config.h
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			make -j"$(nproc)" CFLAGS="${CPPFLAGS:-} ${CFLAGS:-}" LDFLAGS="${LDFLAGS:-}" \
				COPTS="$COPTS" PREFIX=/usr BINDIR=/usr/bin all-i18n
			make -C contrib/lease-tools CFLAGS="${CPPFLAGS:-} ${CFLAGS:-}" LDFLAGS="${LDFLAGS:-}" \
				COPTS="$COPTS" all
		]],
			{ SRC = src, COPTS = copts }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	sh.run(
		[[
		cd "$SRC"
		make CFLAGS="${CPPFLAGS:-} ${CFLAGS:-}" LDFLAGS="${LDFLAGS:-}" COPTS="$COPTS" \
			PREFIX=/usr BINDIR=/usr/bin DESTDIR="$ROOT" install-i18n
		install -Dm644 dbus/dnsmasq.conf "$ROOT/usr/share/dbus-1/system.d/dnsmasq.conf"
		install -Dm644 dnsmasq.conf.example "$ROOT/etc/dnsmasq.conf"
		sed -i 's,%%PREFIX%%,/usr,' "$ROOT/etc/dnsmasq.conf"
		install -Dm644 trust-anchors.conf "$ROOT/usr/share/dnsmasq/trust-anchors.conf"
		install -Dm644 "$PKGLUADIR/files/dnsmasq.service" "$ROOT/usr/lib/systemd/system/dnsmasq.service"
		install -Dm644 "$PKGLUADIR/files/dnsmasq.sysusers" "$ROOT/usr/lib/sysusers.d/dnsmasq.conf"
		install -Dm644 "$PKGLUADIR/files/dnsmasq.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/dnsmasq.conf"
		for tool in dhcp_release dhcp_release6 dhcp_lease_time; do
			install -Dm755 "contrib/lease-tools/$tool" -t "$ROOT/usr/bin"
			install -Dm644 "contrib/lease-tools/$tool.1" -t "$ROOT/usr/share/man/man1"
		done
	]],
		{ SRC = src, COPTS = copts }
	)
	local utils = {
		"usr/bin/dhcp_lease_time",
		"usr/bin/dhcp_release",
		"usr/bin/dhcp_release6",
		"usr/share/man/man1/dhcp_lease_time.1",
		"usr/share/man/man1/dhcp_release.1",
		"usr/share/man/man1/dhcp_release6.1",
	}
	if sub == "utils" then
		files.keep(utils)
	else
		files.remove(utils)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING-v3")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "utils" then
		sh.run([[test -x "$ROOT/usr/bin/dhcp_release"]])
		return true
	end
	-- Built with Arch Linux's features, and the shipped configuration
	-- (with a DHCP range and DNSSEC) is accepted.
	sh.run([[
		"$ROOT/usr/bin/dnsmasq" --version | tee version.txt
		for feature in DNSSEC conntrack DBus IDN2 nftset; do
			grep -q "$feature" version.txt
		done
		conf="$(mktemp)"
		cat "$ROOT/etc/dnsmasq.conf" > "$conf"
		printf 'dhcp-range=192.0.2.10,192.0.2.50,12h\nenable-tftp\ntftp-root=/srv/tftp\nconf-file=%s\ndnssec\n' \
			"$ROOT/usr/share/dnsmasq/trust-anchors.conf" >> "$conf"
		"$ROOT/usr/bin/dnsmasq" --test --conf-file="$conf"
		rm -f "$conf" version.txt
	]])
	return true
end
