local version = ZOI.VERSION or "0.4.9.18"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Upstream's release tarball, pinned by hash: upstream signs a file with its
-- sha256, not the tarball, which Zoi cannot check. The sha512 is Fedora's
-- sources', Gentoo's Manifest's and Alpine Linux's APKBUILD's, the sha256
-- Arch Linux's PKGBUILD's, which checks that signature; both are checked.
local sha512 =
	"fd872217afb67926a1cb109b098be01cecf250ace01ce2208aef410c67b96225c38ff33dc44d00f1be711b84bac6beeaf82f006362d52aada1c0608c958cdb06"
local sha256 = "d40321e3b9fadd8783e2c9d1606586592f2c65184b1c6e81d1fbe3fd586cdc59"

-- Tor, the anonymizing network: a client with a SOCKS proxy on
-- localhost:9050, onion services and relays, as Arch Linux builds it (with
-- the GPL parts, proof of work against floods of onion services). For
-- browsing, use Tor Browser (@extra/torbrowser-launcher): a normal browser
-- over this proxy can still be recognised.
--
-- tor.service, off until enabled, runs as the user tor from the start, not
-- as root as upstream's, in a tight sandbox (files/); its defaults are in
-- /usr/share/tor/defaults-torrc, so /etc/tor/torrc is upstream's example
-- unchanged. Its data, with the keys of onion services, is in /var/lib/tor
-- and only the user tor can read it.

metadata({
	name = "tor",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Anonymizing overlay network",
	website = "https://www.torproject.org/",
	git = "https://gitlab.torproject.org/tpo/core/tor",
	license = "BSD-3-Clause AND LGPL-3.0-only AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Tor Project, Inc.",
		website = "https://www.torproject.org/",
	},
	bins = { "tor", "tor-gencert", "tor-print-ed-signing-cert", "tor-resolve", "torify" },
	backup = { "${usrroot}/etc/tor/torrc" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "tor" },
		hints = { dnf = "tor", pacman = "tor", apt = "tor" },
	},
	tags = { "c", "networking", "privacy", "daemon", "proxy" },
	sources = {
		{
			url = {
				"https://dist.torproject.org/tor-" .. version .. ".tar.gz",
				"https://archive.torproject.org/tor-package-archive/tor-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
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
					"zoi:@core/libcap",
					"zoi:@core/libevent",
					"zoi:@core/libseccomp",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
			"zoi:@core/libcap",
			"zoi:@core/libevent",
			"zoi:@core/libseccomp",
			"zoi:@core/openssl",
			"zoi:@core/systemd:libs",
			"zoi:@core/xz",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
		},
	},
})

service({
	units = {
		systemd = { "tor.service" },
	},
})

local src = "tor-" .. version

function prepare()
	sh.run([[
		patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-no-openssl-version-warning.patch"
	]], { SRC = src })
end

function build()
	autotools.configure(src, {
		"--sysconfdir=/etc",
		"--localstatedir=/var",
		"--enable-gpl",
		"--enable-lzma",
		"--enable-systemd",
		"--enable-zstd",
		"--disable-html-manual",
	})
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[
		f="$PKGLUADIR/files"
		mv "$ROOT/etc/tor/torrc.sample" "$ROOT/etc/tor/torrc"
		install -Dm644 "$f/defaults-torrc" "$ROOT/usr/share/tor/defaults-torrc"
		install -Dm644 "$f/tor.service" "$ROOT/usr/lib/systemd/system/tor.service"
		install -Dm644 "$f/tor.sysusers" "$ROOT/usr/lib/sysusers.d/tor.conf"
	]])
	zlicense(src .. "/LICENSE")
end

function test()
	-- As Arch Linux, not upstream's own tests (some need a network). The
	-- staged tor accepts the installed configuration, was built with what
	-- was asked for, and hashes a control password.
	sh.run([[
		t="$ROOT/usr/bin/tor"
		"$t" --version > tor-version
		grep -qF "Tor version $VER" tor-version
		"$t" --list-modules | grep -q 'pow: yes'
		sed "s|/var/lib/tor|$PWD/tor-data|" "$ROOT/usr/share/tor/defaults-torrc" > defaults-test
		"$t" --defaults-torrc defaults-test -f "$ROOT/etc/tor/torrc" --verify-config
		"$t" --quiet --hash-password zoi | grep -q '^16:'
		test -s "$ROOT/usr/share/tor/geoip"
		for l in libsystemd.so.0 libseccomp.so.2 libzstd.so.1 liblzma.so.5; do
			readelf -d "$t" | grep -qF "[$l]"
		done
	]], { VER = version })
	return true
end
