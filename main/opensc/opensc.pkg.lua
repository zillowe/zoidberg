local version = ZOI.VERSION or "0.27.1"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset); the hash matches
-- Fedora's sources file, Alpine Linux's APKBUILD and Gentoo's Manifest
-- (sha512). Arch Linux builds the same tag from git. Upstream signs
-- nothing.
local sha512 =
	"1d435938d5db45ffc60e2ac2512c42bc7ee893991d213b19033a60cabca19a7ddd5bf1f71bb172dcb77220bfa87abe92564b3edc878f22a87dfd4e7bcacf662f"

-- OpenSC: the PKCS#11 module (opensc-pkcs11.so, registered with p11-kit)
-- and tools (pkcs11-tool, pkcs15-tool, opensc-tool, ...) for smart cards
-- and USB tokens: PIV, OpenPGP cards, YubiKeys, national eID cards. Built
-- as Arch Linux builds it: PC/SC through pcsclite (@core/pcsclite; the
-- reader drivers are @main/ccid), OpenSSL, secure messaging with OpenPACE
-- (@main/openpace), zlib, readline in opensc-explorer, the manual pages
-- and HTML documentation from DocBook, bash completions, notifications
-- and the pkcs11-register autostart entry, with Arch's two upstream
-- backports for OpenSSL 4 (patches/). Upstream's unit tests run with
-- cmocka (test-only), as Fedora runs them.

metadata({
	name = "opensc",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tools and libraries for smart cards",
	website = "https://github.com/OpenSC/OpenSC/wiki",
	git = "https://github.com/OpenSC/OpenSC",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The OpenSC project",
		website = "https://github.com/OpenSC/OpenSC",
	},
	bins = {
		"opensc-tool",
		"opensc-explorer",
		"pkcs11-tool",
		"pkcs15-tool",
		"pkcs15-init",
		"pkcs15-crypt",
		"piv-tool",
		"openpgp-tool",
		"pkcs11-register",
	},
	provides = { "opensc-pkcs11.so", "libopensc.so" },
	backup = { "${usrroot}/etc/opensc.conf" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "pkcs11-tool", "opensc-tool" },
		hints = { dnf = "opensc", pacman = "opensc", apt = "opensc" },
	},
	tags = { "c", "library", "smartcard", "pkcs11", "security" },
	sources = {
		{
			url = "https://github.com/OpenSC/OpenSC/releases/download/"
				.. version
				.. "/opensc-"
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
					"zoi:@core/bash-completion",
					"zoi:@core/cmocka",
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/openssl",
					-- the p11-kit module directory (opensc.module)
					"zoi:@core/p11-kit",
					"zoi:@core/patch",
					"zoi:@core/pcsclite",
					"zoi:@core/pkgconf",
					"zoi:@core/readline",
					"zoi:@core/tar",
					"zoi:@core/zlib",
					"zoi:@main/openpace",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/openssl",
			"zoi:@core/pcsclite",
			"zoi:@core/readline",
			"zoi:@core/zlib",
			"zoi:@main/openpace",
		},
		optional = {
			"zoi:@main/ccid:USB smart card reader drivers",
		},
	},
})

local src = "opensc-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-Changes-for-OpenSSL-4.0.0.patch"
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0002-Replace-direct-ASN1_STRING-field-access.patch"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	autotools.configure(src, {
		"--sysconfdir=/etc",
		"--with-completiondir=/usr/share/bash-completion/completions",
		"--enable-man",
		"--enable-doc",
		"--enable-readline",
		"--enable-openpace",
		"--enable-openssl",
		"--enable-pcsc",
		"--enable-zlib",
		"--enable-sm",
		"--enable-cmocka",
		"--disable-strict",
		"--disable-static",
		"--with-xsl-stylesheetsdir=/usr/share/xml/docbook/xsl-stylesheets-nons",
	})
	autotools.as_needed(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run(
		[[
		install -Dm644 "$SRC/etc/opensc.conf" "$ROOT/etc/opensc.conf"
		find "$ROOT/usr/lib" -name '*.la' -delete
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zdoc(src .. "/NEWS")
	zdoc(src .. "/README.md")
end

function test()
	-- Upstream's unit tests (cmocka), then the staged module and tools:
	-- the PKCS#11 module loads and reports its slots (none, without
	-- pcscd), opensc-tool lists its card drivers, and the module is
	-- registered with p11-kit.
	autotools.check(src)
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		export OPENSC_CONF="$ROOT/etc/opensc.conf"
		B="$ROOT/usr/bin"
		"$B/opensc-tool" --info | grep -F "$VER"
		"$B/opensc-tool" --list-drivers | grep -qi 'piv'
		"$B/opensc-tool" --list-drivers | grep -qi 'openpgp'
		"$B/pkcs11-tool" --module "$ROOT/usr/lib/opensc-pkcs11.so" --show-info | grep -qi 'OpenSC'
		readelf -d "$ROOT/usr/lib/libopensc.so" | grep -q 'libeac'
		ls "$ROOT"/usr/share/p11-kit/modules/opensc*.module >/dev/null
		ls "$ROOT"/usr/share/man/man1/pkcs11-tool.1* >/dev/null
	]],
		{ VER = version }
	)
	return true
end
