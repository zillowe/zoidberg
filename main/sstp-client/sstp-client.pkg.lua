local version = ZOI.VERSION or "1.0.21"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (the GitLab release's dist package); the
-- hash matches Fedora's sources file (sha512). Upstream signs nothing.
-- Arch Linux builds 1.0.22 from the git tag, with no published tarball
-- hash; 1.0.21 is the latest release with one.
local sha512 =
	"ae83cb8b684eb3cb32fb9d5960bd6ef14a8a0f3f0e1bf2a0d9ac4f93fcaa7cc198bf1f84da9fef52a253486953b4860794d4188ef6e059417d52937b615c185f"

-- sstpc, the client for Microsoft's Secure Socket Tunneling Protocol (PPP
-- over TLS), as Arch Linux builds it: OpenSSL and libevent, the pppd
-- plugin in pppd's plugin directory for the installed ppp version, the
-- libsstp_api library NetworkManager's SSTP plugin
-- (@main/networkmanager-sstp) builds on, and Arch's sample options and
-- ip-up.d profile (files/). The release tarball ships configure (Arch's
-- git build runs autogen.sh). Upstream has no test suite.

metadata({
	name = "sstp-client",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Secure Socket Tunneling Protocol (SSTP) client",
	website = "https://sstp-client.sourceforge.net/",
	git = "https://gitlab.com/sstp-project/sstp-client",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Eivind Næss and the sstp-client contributors",
		website = "https://gitlab.com/sstp-project/sstp-client",
	},
	bins = { "sstpc" },
	provides = { "libsstp_api-0.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "sstpc" },
		libs = { "libsstp_api-0.so" },
		hints = { dnf = "sstp-client", pacman = "sstp-client", apt = "sstp-client" },
	},
	tags = { "c", "vpn", "sstp", "network", "cli" },
	sources = {
		{
			url = "https://gitlab.com/sstp-project/sstp-client/-/releases/"
				.. version
				.. "/downloads/dist-gzip/sstp-client-"
				.. version
				.. ".tar.gz",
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
					"zoi:@core/libevent",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/ppp",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libevent",
			"zoi:@core/openssl",
		},
		optional = {
			"zoi:@core/ppp: run the PPP session (sstpc starts pppd)",
		},
	},
})

local src = "sstp-client-" .. version

function build()
	once.run("built", function()
		sh.run(
			[[
			# The pppd plugin goes to the installed ppp's plugin directory.
			pppd_version="$(pppd --version 2>&1 | awk '{print $3}')"
			cd "$SRC"
			./configure --prefix=/usr --sbindir=/usr/bin --localstatedir=/ \
				--sysconfdir=/etc --with-pppd-plugin-dir="/usr/lib/pppd/$pppd_version"
		]],
			{ SRC = src }
		)
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	sh.run([[
		install -d "$ROOT/etc/sstpc" "$ROOT/etc/ppp/ip-up.d"
		install -Dm644 "$PKGLUADIR/files/sstp.options.sample" "$ROOT/etc/sstpc/sstp.options.sample"
		install -Dm744 "$PKGLUADIR/files/50-sstp.PROFILE.sh.sample" \
			"$ROOT/etc/ppp/ip-up.d/50-sstp.PROFILE.sh.sample"
		rm -rf "$ROOT/var" "$ROOT/run"
		rm -f "$ROOT"/usr/lib/*.la "$ROOT"/usr/lib/pppd/*/*.la
	]])
	zlicense(src .. "/COPYING")
end

function test()
	sh.run([[
		out="$("$ROOT/usr/bin/sstpc" --version 2>&1 || true)"
		echo "$out" | grep -q 'sstpc'
		readelf -d "$ROOT/usr/bin/sstpc" | grep -q 'libevent'
		ls "$ROOT"/usr/lib/pppd/*/sstp-pppd-plugin.so >/dev/null
		test -e "$ROOT/usr/lib/libsstp_api-0.so"
		test -f "$ROOT/usr/include/sstp-client/sstp-api.h"
		test -f "$ROOT/usr/lib/pkgconfig/sstp-client-1.0.pc"
		test -f "$ROOT/usr/share/man/man8/sstpc.8"
	]])
	return true
end
