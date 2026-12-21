local version = ZOI.VERSION or "0.9.5"
local sh = REQUIRE("sh")
-- kernel.org's snapshot of the v0.9.5 tag. Upstream (James Bottomley,
-- D5606E73C8B46271BEAD9ADF814AE47C214854D6) signs only the git tag, which
-- Arch Linux builds; the hash matches Gentoo's Manifest
-- (app-crypt/sbsigntools), which builds the same snapshot.
local sha512 =
	"3b23bdf1855132a91e2063039bd4d14c5564e9cd8f551711aa89a91646ff783afb6e318479e9cf46eedbc914a1eade142398c774d8dbfef8fd1d65cbbe60aabd"
-- The CCAN modules sbsigntools builds with (a git submodule upstream, which
-- its autogen.sh turns into lib/ccan with CCAN's create-ccan-tree): the
-- lib/ccan tree Gentoo generated and builds 0.9.5 with, checked against
-- Gentoo's Manifest.
local ccan_file = "sbsigntool-0.8-ccan.tar.gz"
local ccan_sha512 =
	"6857096879f116f1802eb6b44789cbea7bb24440bc0f16503aeadf5f276fa45943f322f844dbb9abee717655205d82b830143be3a7f4424fd4146b9360674a09"

-- As Arch Linux builds it: upstream's OpenSSL provider support without
-- ENGINE (commit 53922bc1, which Arch cherry-picks; patches/0001, OpenSSL 4
-- has no ENGINE API), -fshort-wchar and no -Werror. Differences from Arch:
-- - The CCAN tree comes from Gentoo's tarball (above) instead of a git
--   checkout, and AUTHORS and ChangeLog (made from the git log by
--   autogen.sh, which needs the checkout) are left out.
-- - Upstream's tests run (Arch runs none): they link a test EFI image
--   with gnu-efi, then sign, verify, attach and detach signatures with
--   test keys. patches/0002 (Gentoo's, from Fedora) spells objcopy's
--   --output-target as binutils 2.46 and later require.

metadata({
	name = "sbsigntools",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tools to add signatures to EFI binaries and drivers",
	website = "https://git.kernel.org/pub/scm/linux/kernel/git/jejb/sbsigntools.git/about",
	git = "https://git.kernel.org/pub/scm/linux/kernel/git/jejb/sbsigntools.git",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jeremy Kerr and James Bottomley",
		website = "https://git.kernel.org/pub/scm/linux/kernel/git/jejb/sbsigntools.git/about",
	},
	bins = {
		"sbattach",
		"sbkeysync",
		"sbsiglist",
		"sbsign",
		"sbvarsign",
		"sbverify",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "sbsign", "sbverify" },
		hints = { dnf = "sbsigntools", pacman = "sbsigntools", apt = "sbsigntool" },
	},
	tags = { "c", "cli", "efi", "secure-boot", "boot" },
	sources = {
		{
			url = {
				"https://git.kernel.org/pub/scm/linux/kernel/git/jejb/sbsigntools.git/snapshot/sbsigntools-"
					.. version
					.. ".tar.gz",
				"https://distfiles.gentoo.org/distfiles/70/sbsigntools-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
		},
		{
			url = {
				"https://distfiles.gentoo.org/distfiles/3a/" .. ccan_file,
				"https://dev.gentoo.org/~tamiko/distfiles/" .. ccan_file,
			},
			sha512 = ccan_sha512,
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
					-- objcopy, for the tests' EFI image.
					"zoi:@core/binutils",
					"zoi:@core/gcc",
					-- efi.h for the EFI variable tools; crt0 and the
					-- linker script for the tests.
					"zoi:@core/gnu-efi",
					-- The manual pages, made from the tools' --help.
					"zoi:@core/help2man",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
					"zoi:@core/util-linux:libs",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/openssl",
			"zoi:@core/util-linux:libs",
		},
	},
})

local src = "sbsigntools-" .. version

function prepare()
	-- autogen.sh's steps without git: the CCAN tree in place, then
	-- automake (which needs AUTHORS and ChangeLog to exist).
	sh.run(
		[[
		cd "$SRC"
		patch -Np1 -i "$PKGLUADIR/patches/0001-openssl-providers-without-engines.patch"
		patch -Np1 -i "$PKGLUADIR/patches/0002-binutils-2.46.patch"
		rm -rf lib/ccan
		mv ../lib/ccan lib/
		rmdir ../lib
		printf 'Authors of sbsigntool:\n\n\tJeremy Kerr\n\tJames Bottomley\n' > AUTHORS
		: > ChangeLog
		aclocal
		autoheader
		autoconf
		automake --add-missing -Wno-portability
	]],
		{ SRC = src }
	)
end

function build()
	sh.run(
		[[
		cd "$SRC"
		CFLAGS="${CFLAGS:-} -fshort-wchar -Wno-error" ./configure \
			--prefix=/usr \
			--bindir=/usr/bin \
			--sbindir=/usr/bin \
			--libexecdir=/usr/lib \
			--mandir=/usr/share/man \
			--sysconfdir=/etc
		make
	]],
		{ SRC = src }
	)
end

function package()
	sh.run([[make -C "$SRC" DESTDIR="$ROOT" install]], { SRC = src })
	zlicense(src .. "/COPYING")
	zdoc(src .. "/NEWS")
	zdoc(src .. "/README")
end

function test()
	-- Upstream's tests, then the staged sbsign and sbverify on the tests'
	-- EFI image: signed with a fresh key, the signature verifies with its
	-- certificate and not with another one.
	sh.run([[make -C "$SRC" check]], { SRC = src })
	sh.run(
		[[
		B="$ROOT/usr/bin"
		"$B/sbsign" --help | grep -q -- --cert
		pe="$PWD/$SRC/tests/test.pecoff"
		w="$(mktemp -d "$PWD/sbsign-test.XXXXXX")"
		cd "$w"
		for k in db other; do
			openssl req -new -x509 -newkey rsa:2048 -nodes -days 1 \
				-subj "/CN=Zoi $k/" -keyout "$k.key" -out "$k.crt" 2>/dev/null
		done
		"$B/sbsign" --key db.key --cert db.crt --output test.signed "$pe"
		"$B/sbverify" --cert db.crt test.signed
		if "$B/sbverify" --cert other.crt test.signed 2>/dev/null; then exit 1; fi
		"$B/sbverify" --list test.signed | grep -q 'CN=Zoi db'
		cd - >/dev/null
		rm -rf "$w"
		ls "$ROOT"/usr/share/man/man1/sbsign.1* >/dev/null
	]],
		{ SRC = src }
	)
	return true
end
