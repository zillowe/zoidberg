local version = ZOI.VERSION or "1.1.4"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset); the hash matches
-- Fedora's sources file and Gentoo's Manifest (sha512). Arch Linux builds
-- the same tag from git. Upstream signs nothing.
local sha512 =
	"962495803b351965ad0d2cda67563ca3f60f36360a1b1523b68715b79b7c6acb413b5bdf483d01a5d11ee936262ff5b45645363bf2857c3e7704a196dc2447a7"

-- OpenPACE, the cryptographic library for the EAC protocols of
-- electronic identity documents and passports (PACE, Terminal and Chip
-- Authentication, card-verifiable certificates) on OpenSSL, as Arch Linux
-- builds it, with Arch's backport of upstream commit 40a5181 (patches/):
-- OpenSSL 4 support. OpenSC (@main/opensc) uses it for secure messaging
-- with German eID cards and other EAC tokens. As Arch, the example and
-- eactest programs go to the documentation directory, not /usr/bin.

metadata({
	name = "openpace",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Cryptographic library for EAC version 2",
	website = "https://frankmorgner.github.io/openpace",
	git = "https://github.com/frankmorgner/openpace",
	-- As Arch Linux (the exception permits linking with OpenSSL).
	license = "GPL-3.0-or-later WITH GPL-3.0-linking-exception",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Frank Morgner and Dominik Oepen",
		website = "https://frankmorgner.github.io/openpace",
	},
	bins = { "cvc-create", "cvc-print", "eac-print" },
	provides = { "libeac.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libeac.so.3" },
		hints = { dnf = "openpace", pacman = "openpace", apt = "libeac3" },
	},
	tags = { "c", "library", "cryptography", "smartcard", "eid" },
	sources = {
		{
			url = "https://github.com/frankmorgner/openpace/releases/download/"
				.. version
				.. "/openpace-"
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
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/help2man",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
					"zoi:@main/gengetopt",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/openssl",
		},
	},
})

local src = "openpace-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-OpenSSL-4-compatibility.patch"
			cd "$SRC"
			autoreconf -fi
		]],
			{ SRC = src }
		)
	end)
end

function build()
	autotools.configure(src, { "--sysconfdir=/etc", "--disable-static" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[
		install -d "$ROOT/usr/share/doc/openpace"
		mv "$ROOT/usr/bin/example" "$ROOT/usr/bin/eactest" "$ROOT/usr/share/doc/openpace/"
		rm -f "$ROOT"/usr/lib/libeac.la
	]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's test suite (eactest runs PACE, TA and CA between
	-- simulated terminal and card), then the staged tools and library.
	autotools.check(src)
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/cvc-create" --version 2>&1 | grep -F "$VER"
		test -x "$ROOT/usr/share/doc/openpace/eactest"
		test ! -e "$ROOT/usr/bin/example"
		readelf -d "$ROOT/usr/lib/libeac.so.3" | grep -q 'libcrypto'
		test -f "$ROOT/usr/include/eac/eac.h"
	]],
		{ VER = version }
	)
	return true
end
