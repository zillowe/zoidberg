-- Arch Linux ships 4.2.2s, which upstream describes as "like 4.2.2 but with a
-- PGP signed git tag" (the 4.2.2 tag was unsigned, its tarball signed). Arch
-- builds that git tag; this builds the signed 4.2.2 release tarball, the same
-- code with its generated files included.
local version = ZOI.VERSION or "4.2.2"
local sha512 = "9a6d672d33a7a6f9baf81429f3345873c6cb1fd5410398b0bfba39426dc1ce8c98dc9d50a65fb47e578c7ce6dffd6b1d4d5c9191f2da94a1ce07dd61c0b5cb59"
-- Release signing key (Moritz Buhl), one of those Arch Linux lists.
local signing_key = "DF46949295D2AA0F3479BF4A965B305B2BFAB54E"

metadata({
	name = "tpm2-tss",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Implementation of the TCG Trusted Platform Module 2.0 Software Stack (TSS2)",
	website = "https://github.com/tpm2-software/tpm2-tss",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The tpm2-software contributors",
		website = "https://tpm2-software.github.io",
	},
	provides = {
		"libtss2-esys.so",
		"libtss2-fapi.so",
		"libtss2-mu.so",
		"libtss2-rc.so",
		"libtss2-sys.so",
		"libtss2-tcti-null.so",
		"libtss2-tctildr.so",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = {
			"libtss2-esys.so.0",
			"libtss2-fapi.so.1",
			"libtss2-mu.so.0",
			"libtss2-policy.so.0",
			"libtss2-rc.so.0",
			"libtss2-sys.so.1",
			"libtss2-tcti-cmd.so.0",
			"libtss2-tcti-device.so.0",
			"libtss2-tcti-i2c-helper.so.0",
			"libtss2-tcti-mssim.so.0",
			"libtss2-tcti-null.so.0",
			"libtss2-tcti-pcap.so.0",
			"libtss2-tcti-spi-helper.so.0",
			"libtss2-tcti-spidev.so.0",
			"libtss2-tcti-swtpm.so.0",
			"libtss2-tctildr.so.0",
		},
		hints = { dnf = "tpm2-tss tpm2-tss-fapi", pacman = "tpm2-tss" },
	},
	backup = {
		"${usrroot}/etc/tpm2-tss/fapi-config.json",
		"${usrroot}/etc/tpm2-tss/fapi-profiles/P_ECCP256SHA256-high-range.json",
		"${usrroot}/etc/tpm2-tss/fapi-profiles/P_ECCP256SHA256-legacy.json",
		"${usrroot}/etc/tpm2-tss/fapi-profiles/P_ECCP256SHA256-low-range.json",
		"${usrroot}/etc/tpm2-tss/fapi-profiles/P_ECCP256SHA256.json",
		"${usrroot}/etc/tpm2-tss/fapi-profiles/P_ECCP384SHA384.json",
		"${usrroot}/etc/tpm2-tss/fapi-profiles/P_RSA2048SHA256-high-range.json",
		"${usrroot}/etc/tpm2-tss/fapi-profiles/P_RSA2048SHA256-legacy.json",
		"${usrroot}/etc/tpm2-tss/fapi-profiles/P_RSA2048SHA256-low-range.json",
		"${usrroot}/etc/tpm2-tss/fapi-profiles/P_RSA2048SHA256.json",
		"${usrroot}/etc/tpm2-tss/fapi-profiles/P_RSA3072SHA384.json",
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/json-c",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					-- systemd-sysusers and systemd-tmpfiles, which make
					-- install looks for (as Arch's makedepends).
					"zoi:@core/systemd",
					"zoi:@core/tar",
					"zoi:@core/util-linux:libs",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/curl",
			"zoi:@core/glibc",
			"zoi:@core/json-c",
			"zoi:@core/openssl",
			"zoi:@core/util-linux:libs",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "tpm2-tss-" .. version .. ".tar.gz"
	cmd(
		[[
		base="https://github.com/tpm2-software/tpm2-tss/releases/download/$VER"
		curl -sSfL --retry 3 --retry-all-errors "$base/tpm2-tss-$VER.tar.gz" -o "tpm2-tss-$VER.tar.gz"
		curl -sSfL --retry 3 --retry-all-errors "$base/tpm2-tss-$VER.tar.gz.asc" -o "tpm2-tss-$VER.tar.gz.asc"
		echo "$SHA512  tpm2-tss-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad upstream signature on " .. tarball)
	end
	-- The release tarball carries its VERSION file, so configure treats it
	-- as a release (no -Werror) without Arch's bootstrap edit.
	cmd([[tar -xf "tpm2-tss-$VER.tar.gz"]], opts)
end

function build()
	-- Options follow Arch Linux's PKGBUILD, except --enable-unit and
	-- --enable-integration: they only build the test suites (and need
	-- cmocka, swtpm and libtpms, which Zoidberg lacks), and Zoi does not run
	-- `make check`. Arch also disables LTO because those tests fail with it.
	cmd(
		[[
		cd "tpm2-tss-$VER"
		./configure \
			--disable-defaultflags \
			--disable-tcti-i2c-ftdi \
			--disable-tcti-libtpms \
			--disable-tcti-spi-ftdi \
			--disable-tcti-spi-ltt2go \
			--disable-weakcrypto \
			--localstatedir=/var \
			--prefix=/usr \
			--sysconfdir=/etc \
			--with-runstatedir=/run \
			--with-sysusersdir=/usr/lib/sysusers.d \
			--with-tmpfilesdir=/usr/lib/tmpfiles.d \
			--with-udevrulesprefix=60-
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	-- As Arch Linux: factory copies of the FAPI configuration, which the
	-- tmpfiles.d entry restores into /etc when it is missing. The tss user
	-- and the FAPI directories come from the sysusers.d and tmpfiles.d
	-- entries, applied by systemd's hooks.
	cmd(
		[[
		cd "tpm2-tss-$VER"
		make DESTDIR="$ROOT" install
		factory="$ROOT/usr/share/factory/etc/tpm2-tss"
		install -Dm644 "$ROOT/etc/tpm2-tss/fapi-config.json" -t "$factory/"
		install -Dm644 "$ROOT/etc/tpm2-tss/fapi-profiles/"*.json -t "$factory/fapi-profiles/"
		install -Dm644 "$PKGLUADIR/files/tpm2-tss.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/tpm2-tss.conf"
		# Arch's !emptydirs: drop the empty state directories make install
		# creates; tpm2-tss-fapi.conf (tmpfiles.d) creates them with the
		# right owner.
		for dir in "$ROOT/run" "$ROOT/var"; do
			if [ -d "$dir" ]; then
				find "$dir" -depth -type d -empty -delete
			fi
		done
	]],
		opts
	)

	zlicense("tpm2-tss-" .. version .. "/LICENSE")
end

function test()
	cmd([[test -e "$ROOT/usr/lib/libtss2-esys.so.0"]], opts)
	cmd([[test -e "$ROOT/usr/lib/libtss2-tctildr.so.0"]], opts)
	return true
end
