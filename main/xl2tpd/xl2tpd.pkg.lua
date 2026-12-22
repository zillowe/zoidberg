local version = ZOI.VERSION or "1.3.21"
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.3.21 tag; the hash matches Arch Linux's
-- PKGBUILD (sha256). Upstream signs nothing.
local sha256 = "4b1c49f0fec133a7ff229561b807d9990b14b73432839d65730b1e10f311bb27"

-- xl2tpd, the Layer 2 Tunnelling Protocol daemon (L2TP over pppd), as Arch
-- Linux builds it: xl2tpd, xl2tpd-control and pfc (the pcap filter
-- compiler, with libpcap), plus Arch's client and server example
-- configurations, pppd options file, systemd unit and tmpfiles file
-- (files/). NetworkManager's L2TP plugin (@main/networkmanager-l2tp) runs
-- it. Upstream has no test suite.

metadata({
	name = "xl2tpd",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "An open source implementation of the L2TP maintained by Xelerance Corporation",
	website = "https://github.com/xelerance/xl2tpd",
	git = "https://github.com/xelerance/xl2tpd",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Xelerance Corporation and the xl2tpd contributors",
		website = "https://github.com/xelerance/xl2tpd",
	},
	bins = { "pfc", "xl2tpd", "xl2tpd-control" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "xl2tpd" },
		hints = { dnf = "xl2tpd", pacman = "xl2tpd", apt = "xl2tpd" },
	},
	backup = { "${usrroot}/etc/ppp/options.l2tpd" },
	tags = { "c", "vpn", "l2tp", "network", "daemon" },
	sources = {
		{
			url = "https://github.com/xelerance/xl2tpd/archive/v" .. version .. ".tar.gz",
			name = "xl2tpd-" .. version .. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libpcap",
			"zoi:@core/ppp",
		},
	},
})

local src = "xl2tpd-" .. version

function build()
	sh.run([[make -C "$SRC" -j"$(nproc)" PREFIX=/usr SBINDIR=/usr/bin]], { SRC = src })
end

function package()
	sh.run(
		[[
		make -C "$SRC" PREFIX=/usr DESTDIR="$ROOT" SBINDIR="$ROOT/usr/bin" install

		files="$PKGLUADIR/files"
		install -Dm644 "$files/xl2tpd.conf.client-example" -t "$ROOT/etc/xl2tpd"
		install -Dm644 "$files/xl2tpd.conf.server-example" -t "$ROOT/etc/xl2tpd"
		install -Dm644 "$files/options.l2tpd" -t "$ROOT/etc/ppp"
		install -Dm644 "$files/xl2tpd.service" -t "$ROOT/usr/lib/systemd/system"
		install -Dm644 "$files/xl2tpd.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/xl2tpd.conf"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	sh.run(
		[[
		test -x "$ROOT/usr/bin/xl2tpd"
		test -x "$ROOT/usr/bin/xl2tpd-control"
		readelf -d "$ROOT/usr/bin/pfc" | grep -q 'libpcap'
		# xl2tpd prints its version in the usage text.
		out="$("$ROOT/usr/bin/xl2tpd" -h 2>&1 || true)"
		echo "$out" | grep -q "xl2tpd version"
		test -f "$ROOT/usr/share/man/man8/xl2tpd.8"
		test -f "$ROOT/usr/lib/systemd/system/xl2tpd.service"
		test -f "$ROOT/etc/ppp/options.l2tpd"
	]]
	)
	return true
end
