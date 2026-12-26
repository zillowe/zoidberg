local version = ZOI.VERSION or "9.21"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball; the hash matches Fedora's sources file (sha512) and
-- Arch Linux's PKGBUILD (sha256).
local sha512 =
	"1442139e8a15be604cab7be552a3e7fe9ed68a678c9253f5cb335cd8ae28493ae1296b5481e93db4873d7d45135f8345276c81295961c73c5865cc481cb7d1e4"
-- No signature check for 9.21 only: its signature is good by GnuPG, made
-- 2026-06-16 with BE07D9FD54809AB2C4B0FF5F63762CDA67E2F359 (David Woodhouse,
-- listed by Arch Linux and Fedora), but Zoi's verifier refuses the key, whose
-- self-signatures at that time were SHA-1. The pinned hash is the trust anchor.
-- The key has a newer self-signature since 2026-12-02: the next upstream
-- release brings the check back (sig, keys and the key file).

-- OpenConnect, the client for Cisco AnyConnect, Juniper/Pulse, Palo Alto
-- GlobalProtect, Fortinet, F5 and Array SSL VPNs, as Arch Linux builds it:
-- GnuTLS (with TPM 2 keys through tpm2-tss and PKCS#11 through p11-kit),
-- libproxy, GSSAPI (krb5), PC/SC smart cards, LZ4 compression, the bundled
-- JSON parser, RSA SecurID soft tokens (stoken), PSKC token files
-- (libpskc, from oath-toolkit), the CSD/HIP/TNCC helper scripts and the
-- HTML manual. As Arch Linux (through its vpnc package), the routing
-- helper /etc/vpnc/vpnc-script comes from @main/vpnc:script. Plasma's
-- network applet builds its OpenConnect VPN plugins on libopenconnect.
-- Upstream's tests run in test() (the ones needing ocserv, socket_wrapper
-- or Flask skip themselves).
--   main: the client, library and helper scripts
--   dev:  the header, .so link and pkg-config file

metadata({
	name = "openconnect",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Open client for Cisco AnyConnect VPN",
	website = "https://www.infradead.org/openconnect/",
	git = "https://gitlab.com/openconnect/openconnect",
	license = "LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Woodhouse and the OpenConnect contributors",
		website = "https://www.infradead.org/openconnect/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "openconnect" },
		dev = {},
	},
	sub_provides = {
		main = { "libopenconnect.so" },
		dev = {},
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
			libs = { "libopenconnect.so.5" },
			hints = { dnf = "openconnect", pacman = "openconnect", apt = "openconnect" },
		},
	},
	tags = { "vpn", "network", "anyconnect", "globalprotect", "cli", "library" },
	sources = {
		{
			url = "https://www.infradead.org/openconnect/download/openconnect-" .. version .. ".tar.gz",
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
					"zoi:@core/gettext",
					"zoi:@core/gmp",
					"zoi:@core/gnutls",
					"zoi:@core/groff",
					"zoi:@core/intltool",
					"zoi:@core/krb5",
					"zoi:@core/libtasn1",
					"zoi:@core/libxml2",
					"zoi:@core/lz4",
					"zoi:@core/make",
					"zoi:@core/nettle",
					"zoi:@core/p11-kit",
					"zoi:@core/pcsclite",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/tpm2-tss",
					"zoi:@core/zlib",
					"zoi:@main/libproxy:dev",
					"zoi:@main/oath-toolkit:dev",
					"zoi:@main/stoken:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/gmp",
					"zoi:@core/gnutls",
					"zoi:@core/krb5",
					"zoi:@core/libtasn1",
					"zoi:@core/libxml2",
					"zoi:@core/lz4",
					"zoi:@core/nettle",
					"zoi:@core/p11-kit",
					"zoi:@core/pcsclite",
					"zoi:@core/tpm2-tss",
					"zoi:@core/zlib",
					"zoi:@main/libproxy",
					"zoi:@main/oath-toolkit",
					"zoi:@main/stoken",
					"zoi:@main/vpnc:script",
					"zoi:@main/xdg-utils",
				},
				optional = {
					"zoi:@core/python: the TNCC wrapper (tncc-wrapper.py)",
				},
			},
			dev = {
				required = {
					"zoi:@main/openconnect",
					-- Its .pc files require these.
					"zoi:@main/libproxy:dev",
					"zoi:@main/oath-toolkit:dev",
					"zoi:@main/stoken:dev",
				},
			},
		},
	},
})

local src = "openconnect-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libopenconnect.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sbindir=/usr/bin",
			"--libexecdir=/usr/lib",
			"--disable-static",
			"--with-vpnc-script=/etc/vpnc/vpnc-script",
			"--with-stoken",
			"--with-libpskc",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING.LGPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- client and library.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libopenconnect.so.5"
			readelf -d "$ROOT/usr/lib/libopenconnect.so.5" | grep -q 'libgnutls\.so'
			readelf -d "$ROOT/usr/lib/libopenconnect.so.5" | grep -q 'libproxy\.so'
			readelf -d "$ROOT/usr/lib/libopenconnect.so.5" | grep -q 'libstoken\.so'
			readelf -d "$ROOT/usr/lib/libopenconnect.so.5" | grep -q 'libpskc\.so'
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/openconnect" --version | grep -q "v$VER"
			test -x "$ROOT/usr/lib/openconnect/csd-post.sh"
			test -f "$ROOT/usr/share/man/man8/openconnect.8"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/openconnect.h"
			test -L "$ROOT/usr/lib/libopenconnect.so"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion openconnect)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
