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
	revision = "1",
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
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/efivar",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/tpm2-tss",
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
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "tpm2-tools-" .. version .. ".tar.gz"
	cmd(
		[[
		base="https://github.com/tpm2-software/tpm2-tools/releases/download/$VER"
		curl -sSfL --retry 3 --retry-all-errors "$base/tpm2-tools-$VER.tar.gz" -o "tpm2-tools-$VER.tar.gz"
		curl -sSfL --retry 3 --retry-all-errors "$base/tpm2-tools-$VER.tar.gz.asc" -o "tpm2-tools-$VER.tar.gz.asc"
		echo "$SHA512  tpm2-tools-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad upstream signature on " .. tarball)
	end
	-- The release tarball carries its VERSION file and configure, so it
	-- builds as a release (no -Werror) without Arch's bootstrap step.
	cmd(
		[[
		tar -xf "tpm2-tools-$VER.tar.gz"
		cd "tpm2-tools-$VER"
		patch -Np1 -i "$PKGLUADIR/patches/0001-include-openssl-err-h.patch"
	]],
		opts
	)
end

function build()
	-- As Arch Linux's PKGBUILD (efivar made required, for tpm2_eventlog's
	-- UEFI variable printing), except --enable-unit: the unit tests need
	-- CMocka and the integration tests a software TPM (swtpm, tpm2-abrmd),
	-- which Zoidberg lacks. Arch also disables LTO for those tests.
	cmd(
		[[
		cd "tpm2-tools-$VER"
		./configure --prefix=/usr --with-efivar=yes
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
	-- Talking to a TPM needs one; the version and the links do not.
	cmd(
		[[
		"$ROOT/usr/bin/tpm2" --version | grep -F "$VER"
		for tool in tpm2_getrandom tpm2_pcrread tpm2_createprimary tpm2_eventlog; do
			test -L "$ROOT/usr/bin/$tool"
		done
	]],
		opts
	)
	return true
end
