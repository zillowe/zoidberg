local version = ZOI.VERSION or "3.8.14"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"d28911cb6176ada9d90e5611f065d8a56744cc63771ca73a0544f4cf07eb4e33c6c07debd3ef471ffe8fa0fbf327ff8393a998c95c64ddae788514adc5d8f266"
-- Release signing key (Alexander Sosedkin), matches Arch Linux's
-- validpgpkeys. Releases are signed by its subkey
-- A6AB53A01D237A94F9EEC4D0412748A40AFCC2FB.
local signing_key = "E987AB7F7E89667776D05B3BB0E9DD20B29F1432"

-- As Arch Linux builds it, now with leancrypto (for ML-DSA and ML-KEM, as
-- Arch and Rocky Linux build it), and upstream's test suite. Beyond Arch
-- Linux: libgnutls-dane and danetool (DANE/TLSA certificate checks through
-- libunbound), as Rocky Linux's gnutls-dane. Rocky Linux
-- ships 3.8.10; its CVE patches are the fixes of 3.8.12 and 3.8.13.
--
-- It follows the system-wide policy (core/crypto-policies), as Fedora's. Not
-- with Fedora's --with-default-priority-string=@SYSTEM: that fails when there
-- is no policy, while GnuTLS uses the policy by itself when there is one, and
-- its own defaults (NORMAL) otherwise. /etc/gnutls/config is no longer
-- shipped (it only said that KTLS is off, the default); one the user made
-- replaces the policy (patches/own-config-first.patch).

metadata({
	name = "gnutls",
	repo = "core",
	version = version,
	revision = "4",
	-- No link-time optimisation, as Fedora: GCC's analyzer, which the build
	-- turns on, then runs at every link too, for minutes each.
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	debug = { sub_package = true },
	description = "A library which provides a secure layer over a reliable transport layer",
	website = "https://www.gnutls.org/",
	license = "GPL-3.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GnuTLS Project",
		website = "https://www.gnutls.org",
	},
	bins = {
		"certtool",
		"danetool",
		"gnutls-cli",
		"gnutls-cli-debug",
		"gnutls-serv",
		"ocsptool",
		"p11tool",
		"psktool",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libgnutls-openssl.so.27", "libgnutls.so.30", "libgnutlsxx.so.30" },
		hints = { dnf = "gnutls gnutls-c++", pacman = "gnutls" },
	},
	tags = { "c", "library", "tls", "crypto" },
	sources = {
		{
			url = {
				"https://www.gnupg.org/ftp/gcrypt/gnutls/v" .. (version:match("^(%d+%.%d+)")) .. "/gnutls-" .. version .. ".tar.xz",
				"https://gnupg.org/ftp/gcrypt/gnutls/v" .. (version:match("^(%d+%.%d+)")) .. "/gnutls-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sig = ".sig",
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
					"zoi:@core/gmp",
					"zoi:@core/leancrypto",
					"zoi:@core/libidn2",
					"zoi:@core/libtasn1",
					"zoi:@core/libunistring",
					"zoi:@core/make",
					-- netstat, for the test suite's free-port lookup
					"zoi:@core/net-tools",
					"zoi:@core/nettle",
					"zoi:@core/p11-kit",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
					"zoi:@core/tpm2-tss",
					-- libgnutls-dane.
					"zoi:@core/unbound:libs",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			-- its .pc file requires brotli's
			"zoi:@core/brotli:dev",
			"zoi:@core/brotli:libs",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/gmp",
			"zoi:@core/leancrypto",
			"zoi:@core/libidn2",
			"zoi:@core/libtasn1",
			"zoi:@core/libunistring",
			"zoi:@core/nettle",
			"zoi:@core/p11-kit",
			-- libunbound, linked by libgnutls-dane.
			"zoi:@core/unbound:libs",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
		},
		optional = {
			"zoi:@core/dnssec-anchors: DNSSEC root trust anchor for DANE checks",
		},
	},
})

local src = "gnutls-" .. version

function prepare()
	sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/own-config-first.patch"]], { SRC = src })
end

function build()
	-- Arch Linux's options, plus libdane (beyond Arch, see above) with the
	-- root trust anchor dnssec-anchors installs (as unbound uses it). TPM
	-- 1.2 (trousers) is disabled explicitly so the build machine's library
	-- is never picked up; Arch builds without it as well. zlib, brotli, zstd
	-- and tpm2-tss are dlopen()ed at run time.
	autotools.configure(src, {
		"--sysconfdir=/etc",
		"--disable-static",
		"--with-idn",
		"--with-brotli",
		"--with-zstd",
		"--with-tpm2",
		"--without-tpm",
		"--enable-libdane",
		"--with-unbound-root-key-file=/etc/trusted-key.key",
		"--enable-openssl-compatibility",
		"--with-default-trust-store-pkcs11=pkcs11:",
		"--with-system-priority-file=/etc/crypto-policies/back-ends/gnutls.config",
		"--enable-ktls",
		"--with-leancrypto",
	})
	autotools.as_needed(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[
		rm -f "$ROOT/usr/share/info/dir"
		find "$ROOT/usr/lib" -name '*.la' -delete
	]])
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LESSERv2")
end

function test()
	-- Upstream's test suite, as Arch Linux runs it (the TPM2 tests skip
	-- themselves without a software TPM, which Arch does not have either);
	-- then the staged certtool makes a self-signed ML-DSA certificate, which
	-- needs leancrypto, and an ECDSA one, and verifies the latter.
	autotools.check(src)
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		ct="$ROOT/usr/bin/certtool"
		"$ct" --version | grep -qF "$VER"
		# The system-wide policy's path, and the defaults without one.
		grep -qaF /etc/crypto-policies/back-ends/gnutls.config "$ROOT/usr/lib/libgnutls.so.30"
		GNUTLS_SYSTEM_PRIORITY_FILE=/nonexistent "$ROOT/usr/bin/gnutls-cli" -l --priority NORMAL |
			grep -q TLS_AES_256_GCM_SHA384
		w="$(mktemp -d "$PWD/gnutls-test.XXXXXX")"
		cd "$w"
		printf 'cn = "zoi test"\nca\ncert_signing_key\nexpiration_days = 1\n' > tmpl
		"$ct" --generate-privkey --key-type ecdsa --outfile ec.key
		"$ct" --generate-self-signed --load-privkey ec.key --template tmpl --outfile ec.crt
		"$ct" --verify --load-ca-certificate ec.crt --infile ec.crt
		"$ct" --generate-privkey --key-type mldsa65 --outfile ml.key
		"$ct" --generate-self-signed --load-privkey ml.key --template tmpl --outfile ml.crt
		"$ct" -i --infile ml.crt | grep -qi 'ML-DSA-65'
		# libgnutls-dane, linked to libunbound.
		readelf -d "$ROOT/usr/lib/libgnutls-dane.so.0" | grep -q 'libunbound'
		"$ROOT/usr/bin/danetool" --version | grep -qF "$VER"
		"$ROOT/usr/bin/danetool" --tlsa-rr --host zoi.example --load-certificate ec.crt | grep -q '_443._tcp.zoi.example'
		cd - >/dev/null
		rm -rf "$w"
	]], { VER = version })
	return true
end
