local version = ZOI.VERSION or "4.1.1"
local sha512 = "2199b86eb2a40b9b033645cb15e303da3f1618d21b146d9047e727b12ad4529615bb659edeaf43079d3921936c38247c3dd89b8a01171d2b70d9ef114ff85956"
-- Release signing key (OpenSSL <openssl@openssl.org>; signed by subkey
-- C46ED3F2CBEFDA1FDAADA44264ED7B1DCCE71CB2), matches Arch's validpgpkeys.
local signing_key = "B146647E45A7B33947AB226B2A2C87D161692D40"

metadata({
	name = "openssl",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "The Open Source toolkit for cryptography and Transport Layer Security (TLS/SSL)",
	website = "https://www.openssl.org",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The OpenSSL Project Authors",
		website = "https://www.openssl.org",
	},
	bins = {
		"openssl",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libcrypto.so.4", "libssl.so.4" },
		hints = { dnf = "openssl-libs", pacman = "openssl" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	backup = {
		"${usrroot}/etc/ssl/openssl.cnf",
	},
	tags = { "c", "library", "cli", "crypto", "tls" },
	sources = {
		{
			url = "https://github.com/openssl/openssl/releases/download/openssl-" .. version .. "/openssl-" .. version .. ".tar.gz",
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
					"zoi:@core/brotli:dev",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/perl",
					"zoi:@core/tar",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			-- certificate compression (enable-brotli), as Arch Linux
			"zoi:@core/brotli:libs",
			"zoi:@core/glibc",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	cmd(
		[[
		cd "openssl-$VER"
		patch -Np1 -i "$PKGLUADIR/patches/ca-dir.patch"
	]],
		opts
	)
end

function build()
	-- As Arch Linux (brotli, zlib and zstd for certificate compression,
	-- kernel TLS). Fedora's patches (FIPS mode, PROFILE=SYSTEM and turning
	-- SHA-1 signatures off) are not taken: the system-wide policy is read
	-- through openssl.cnf alone, see package().
	cmd(
		[[
		cd "openssl-$VER"

		./Configure \
			--prefix=/usr \
			--openssldir=/etc/ssl \
			--libdir=lib \
			shared enable-ktls enable-brotli enable-zlib enable-zstd \
			enable-ec_nistp_64_gcc_128 linux-x86_64

		# What is installed is built with link-time optimisation, the test
		# and fuzz programs without it, as Fedora does: many of them link
		# the static libcrypto, which was optimised again for each one and
		# took longer than the job may run. The second make must not touch
		# what the first one built.
		make -j"$(nproc)" build_inst_sw
		installed="$(find . -name '*.so*' -type f) libcrypto.a libssl.a apps/openssl"
		sha256sum $installed > ../installed.sha256
		make -j"$(nproc)" build_programs \
			CFLAGS="$CFLAGS -fno-lto" \
			CXXFLAGS="$CXXFLAGS -fno-lto" \
			LDFLAGS="$LDFLAGS -fno-lto"
		sha256sum --quiet -c ../installed.sha256
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "openssl-$VER"

		make DESTDIR="$ROOT" MANDIR=/usr/share/man MANSUFFIX=ssl install_sw install_ssldirs install_man_docs
		chmod 700 "$ROOT/etc/ssl/private"

		# The system-wide policy (core/crypto-policies), as Fedora's
		# openssl.cnf has it; openssl-3 reads the same file. As Fedora, a
		# word OpenSSL does not know is skipped (config_diagnostics): with
		# upstream's 1, one in a policy keeps every program from using TLS.
		sed -i -e 's/^config_diagnostics = 1$/config_diagnostics = 0/' \
			-e "/^providers = provider_sect$/r $PKGLUADIR/files/crypto-policy.cnf" \
			"$ROOT/etc/ssl/openssl.cnf"
		cp "$ROOT/etc/ssl/openssl.cnf" "$ROOT/etc/ssl/openssl.cnf.dist"
	]],
		opts
	)

	zlicense("openssl-" .. version .. "/LICENSE.txt")
end

function test()
	-- Upstream's test suite, as Arch Linux's check() runs it: with the
	-- CA directory patch reverted (its tests write below the configured
	-- directory), then re-applied and CA.pl regenerated. Then the staged
	-- library and tool: the configured directory, brotli, zlib and zstd
	-- linked in, the default provider, and a self-signed certificate made
	-- and verified.
	cmd(
		[[
		(
			cd "openssl-$VER"
			patch -Rp1 -i "$PKGLUADIR/patches/ca-dir.patch"
			make HARNESS_JOBS="$(nproc)" test
			patch -Np1 -i "$PKGLUADIR/patches/ca-dir.patch"
			make apps/CA.pl
		)
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		O="$ROOT/usr/bin/openssl"
		"$O" version | grep -qF "OpenSSL $VER"
		"$O" version -d | grep -qxF 'OPENSSLDIR: "/etc/ssl"'

		# The staged openssl.cnf works without a system-wide policy, follows
		# one, and lets a setting below it win. No error is hidden here.
		c="$PWD/policy-test.cnf"
		grep -qx 'config_diagnostics = 0' "$ROOT/etc/ssl/openssl.cnf"
		ciphers() {
			sed -e 's/^config_diagnostics = 0/config_diagnostics = 1/' \
				-e "s|^.include = /etc/crypto-policies/.*|.include = $1|" \
				-e "s/^# Settings of your own.*/$2/" "$ROOT/etc/ssl/openssl.cnf" > "$c"
			OPENSSL_CONF="$c" "$O" ciphers -s -tls1_2
		}
		ciphers /nonexistent '' | grep -q ECDHE-RSA-CHACHA20-POLY1305
		printf 'CipherString = AES128-SHA\n[req]\ndefault_bits = 2048\n' > "$c.policy"
		test "$(ciphers "$c.policy" '')" = AES128-SHA
		test "$(ciphers "$c.policy" 'CipherString = AES256-SHA')" = AES256-SHA
		needed="$(readelf -d "$ROOT"/usr/lib/libcrypto.so.* | grep NEEDED)"
		for lib in libbrotlienc libbrotlidec libz libzstd; do
			printf '%s\n' "$needed" | grep -qF "[$lib.so"
		done
		"$O" list -providers | grep -qi default
		w="$(mktemp -d "$PWD/openssl-test.XXXXXX")"
		"$O" req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes \
			-subj /CN=zoi.test -days 1 -keyout "$w/key.pem" -out "$w/cert.pem" 2>/dev/null
		"$O" verify -CAfile "$w/cert.pem" "$w/cert.pem" | grep -qF ': OK'
		echo zoi | "$O" dgst -sha256 -sign "$w/key.pem" -out "$w/sig"
		echo zoi | "$O" dgst -sha256 -verify <("$O" x509 -in "$w/cert.pem" -pubkey -noout) -signature "$w/sig"
		rm -rf "$w"
	]],
		opts
	)
	return true
end
