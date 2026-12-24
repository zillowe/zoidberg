-- The signed 4.2.3 release tarball (it fixes GHSA-8fwv-r544-cjrh).
local version = ZOI.VERSION or "4.2.3"
local sha512 = "efd2927e0f7e8909d5b5e5dc59e159c88e48c630cdc443cc52cbed62ce48290a77c0d1478bc1c4146d6342c4abcacce3f66dae90b321a7505c63db2b84ef8444"
-- Release signing key: Juergen Repp, who signed and published 4.2.3 (taken
-- from keys.openpgp.org). Earlier releases were signed by Moritz Buhl
-- (DF46949295D2AA0F3479BF4A965B305B2BFAB54E).
local signing_key = "7A8F470DA9C8B2CACED1DBAAF1B152D9441A2563"

metadata({
	name = "tpm2-tss",
	repo = "core",
	version = version,
	revision = "2",
	-- No link-time optimisation, as Arch Linux (options=(!lto)).
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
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
	tags = { "c", "library", "tpm", "security" },
	sources = {
		-- The release tarball carries its VERSION file, so configure treats it
		-- as a release (no -Werror) without Arch's bootstrap edit.
		{
			url = "https://github.com/tpm2-software/tpm2-tss/releases/download/" .. version .. "/tpm2-tss-" .. version .. ".tar.gz",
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
					-- CMocka for the unit tests (configure checks for it
					-- with --enable-unit); libtpms's headers for
					-- tcti-libtpms.
					"zoi:@core/cmocka",
					"zoi:@core/gcc",
					"zoi:@core/json-c",
					"zoi:@core/libtpms:dev",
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
		optional = {
			-- tcti-libtpms dlopen()s libtpms.so(.0) when it is used.
			"zoi:@core/libtpms: the libtpms TCTI (an in-process software TPM)",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	-- Options follow Arch Linux's PKGBUILD (--enable-unit: the CMocka unit
	-- tests, run by test()), with two differences. tcti-libtpms is built
	-- (Arch disables it), so a TSS2 application can use an in-process
	-- libtpms TPM; the TCTI dlopen()s libtpms. --enable-integration stays
	-- off: besides uthash.h (@main/uthash) and ss, its tests need swtpm at
	-- build time, and @core/swtpm builds against @core/gnutls, which builds
	-- against this package: a build cycle.
	cmd(
		[[
		cd "tpm2-tss-$VER"
		./configure \
			--disable-defaultflags \
			--disable-tcti-i2c-ftdi \
			--disable-tcti-spi-ftdi \
			--disable-tcti-spi-ltt2go \
			--disable-weakcrypto \
			--enable-tcti-libtpms \
			--enable-unit \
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
	-- Upstream's CMocka unit tests (`make check`, as Arch Linux; the
	-- integration tests are not built, see build()). Then the staged
	-- libraries (each TCTI and the FAPI one), their pkg-config files, and
	-- the setup the package adds: the FAPI configuration with its factory
	-- copy, and the sysusers.d, tmpfiles.d and udev rules for the tss user
	-- and /dev/tpm*.
	cmd(
		[[
		make -C "tpm2-tss-$VER" -j"$(nproc)" check || {
			cat "tpm2-tss-$VER"/test-suite.log >&2 || true
			exit 1
		}
		for l in esys.so.0 fapi.so.1 mu.so.0 rc.so.0 sys.so.1 tctildr.so.0 \
			tcti-device.so.0 tcti-libtpms.so.0 tcti-mssim.so.0 tcti-swtpm.so.0; do
			test -e "$ROOT/usr/lib/libtss2-$l" || { echo "missing libtss2-$l" >&2; exit 1; }
		done
		test -f "$ROOT/usr/lib/pkgconfig/tss2-esys.pc"
		test -f "$ROOT/etc/tpm2-tss/fapi-config.json"
		cmp "$ROOT/etc/tpm2-tss/fapi-config.json" "$ROOT/usr/share/factory/etc/tpm2-tss/fapi-config.json"
		test -f "$ROOT/usr/lib/tmpfiles.d/tpm2-tss.conf"
		ls "$ROOT"/usr/lib/sysusers.d/*tpm2*.conf >/dev/null
		ls "$ROOT"/usr/lib/udev/rules.d/60-tpm-udev.rules >/dev/null
	]],
		opts
	)
	return true
end
