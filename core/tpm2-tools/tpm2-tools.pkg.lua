local version = ZOI.VERSION or "5.8"
-- The signed release tarball. The hash matches Gentoo's Manifest (sha512).
local sha512 = "0bea68505a773f75476a1e0ea2abd8336a16f0b8900006512a81019708f04b50dbb7960922b37821278825305d33e042f82da2125e7409dacbd139cd52474e82"
-- Release signing key (Andreas Fuchs), who signed 5.8; one of those Arch
-- Linux lists, taken from keys.openpgp.org.
local signing_key = "D533275B0123D0A679F51FF48F4F9A45D7FFEE74"

metadata({
	name = "tpm2-tools",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Trusted Platform Module 2.0 tools based on tpm2-tss",
	website = "https://github.com/tpm2-software/tpm2-tools",
	git = "https://github.com/tpm2-software/tpm2-tools",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The tpm2-software contributors",
		website = "https://tpm2-software.github.io",
	},
	-- tpm2 is a multi-call binary; the tpm2_* commands are links to it.
	bins = { "tpm2" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "tpm2" },
		hints = { dnf = "tpm2-tools", pacman = "tpm2-tools" },
	},
	tags = { "c", "cli", "tpm", "security" },
	sources = {
		{
			url = "https://github.com/tpm2-software/tpm2-tools/releases/download/" .. version .. "/tpm2-tools-" .. version .. ".tar.gz",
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
					"zoi:@core/efivar",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/tpm2-tss",
					-- what configure requires for --enable-unit (Arch
					-- Linux's checkdepends): CMocka, expect, ss, swtpm,
					-- tpm2-abrmd, libuuid, PyYAML,
					-- shasum (Perl) and xxd
					"zoi:@core/cmocka",
					"zoi:@core/expect",
					"zoi:@core/iproute2",
					"zoi:@core/perl",
					"zoi:@core/python/pyyaml",
					"zoi:@core/swtpm",
					"zoi:@core/util-linux:libs",
					"zoi:@core/vim",
					-- Upstream's check target always fails without it.
					"zoi:@main/pandoc",
					"zoi:@main/tpm2-abrmd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/curl",
			"zoi:@core/efivar",
			"zoi:@core/glibc",
			"zoi:@core/openssl",
			"zoi:@core/tpm2-tss",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	-- The release tarball carries its VERSION file and configure, so it
	-- builds as a release (no -Werror) without Arch's bootstrap step.
	cmd(
		[[
		cd "tpm2-tools-$VER"
		patch -Np1 -i "$PKGLUADIR/patches/0001-include-openssl-err-h.patch"
		# Upstream's fix for two FAPI tests that fail in 5.8 (#3606; Arch
		# Linux removes them): they looked for libtss2-fapi with ldconfig.
		patch -Np1 -i "$PKGLUADIR/patches/0002-fix-fapi-sign-verify-test.patch"
	]],
		opts
	)
end

function build()
	-- As Arch Linux's PKGBUILD (efivar made required, for tpm2_eventlog's
	-- UEFI variable printing), with the unit and integration tests
	-- (--enable-unit), which run against swtpm through tpm2-abrmd.
	cmd(
		[[
		cd "tpm2-tools-$VER"
		# The tests need Perl's shasum, which only login shells have on PATH.
		export PATH="$PATH:/usr/bin/core_perl"
		./configure --prefix=/usr --with-efivar=yes --enable-unit
		make
	]],
		opts
	)
end

function package()
	cmd([[make -C "tpm2-tools-$VER" DESTDIR="$ROOT" install]], opts)

	zlicense("tpm2-tools-" .. version .. "/docs/LICENSE")
end

function test()
	-- Upstream's unit and integration tests (Arch Linux's check(), on
	-- swtpm); then the staged version and links.
	cmd(
		[[
		export PATH="$PATH:/usr/bin/core_perl"
		# In parallel, as upstream's CI: one after the other takes 20 minutes.
		make -k -j"$(nproc)" -C "tpm2-tools-$VER" check || { cat "tpm2-tools-$VER"/test-suite.log; exit 1; }
		"$ROOT/usr/bin/tpm2" --version | grep -F "$VER"
		for tool in tpm2_getrandom tpm2_pcrread tpm2_createprimary tpm2_eventlog; do
			test -L "$ROOT/usr/bin/$tool"
		done
		# Every manual page of the release tarball is installed.
		for page in "tpm2-tools-$VER"/man/man1/*.1; do
			ls "$ROOT/usr/share/man/man1/${page##*/}"* >/dev/null
		done
	]],
		opts
	)
	return true
end
