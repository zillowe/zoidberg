local version = ZOI.VERSION or "1.26.0"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"3f4ecf8720d3b43034b120111e804e453044d159fe1a69134a599260be80f6c600810679b2d285c271321e9e88b3ce127c6793d5c142a746278038d807208bbf"
-- Upstream signs releases (subkey 516B622918D15C478AB1EA3A5339A2BE82E07DEC of
-- key F4F3B91474D1EB29889BD0EF7E8403D5D673C366, Tatsuhiro Tsujikawa, Arch's
-- validpgpkeys), but the subkey is only bound with a SHA-1 signature, which
-- Zoi's verifier rejects. The signature was checked with gpg when this hash
-- was recorded, and the hash matches Gentoo's Manifest; the pinned hash is
-- the trust anchor.

-- As Arch Linux builds it, with the OpenSSL crypto backend only (see
-- build()) and upstream's tests, which Arch does not run.

metadata({
	name = "libngtcp2",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Implementation of IETF QUIC protocol",
	website = "https://github.com/ngtcp2/ngtcp2",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The ngtcp2 project",
		website = "https://nghttp2.org/ngtcp2/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libngtcp2.so.16", "libngtcp2_crypto_ossl.so.0" },
		hints = { dnf = "ngtcp2 ngtcp2-crypto-ossl", pacman = "libngtcp2" },
	},
	tags = { "c", "library", "quic", "networking" },
	sources = {
		{
			url = "https://github.com/ngtcp2/ngtcp2/releases/download/v" .. version .. "/ngtcp2-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
					"zoi:@core/xz",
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

local src = "ngtcp2-" .. version

function build()
	-- Crypto backend: OpenSSL only (libngtcp2_crypto_ossl, using the QUIC API
	-- of OpenSSL >= 3.5; Zoidberg ships 4.x). This is the backend curl uses.
	-- Arch additionally builds the GnuTLS backend; nothing in Zoidberg needs
	-- it, so it is disabled explicitly, as are the other TLS stacks so the
	-- build host's copies are never picked up. Brotli is only used by the
	-- examples, which --enable-lib-only (as on Arch) does not build.
	autotools.configure(src, {
		"--disable-static",
		"--enable-lib-only",
		"--with-openssl",
		"--without-gnutls",
		"--without-boringssl",
		"--without-picotls",
		"--without-wolfssl",
		"--without-jemalloc",
	})
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (QUIC packet, frame, congestion control and
	-- connection state tests, without the network); then the staged
	-- libraries and their version.
	autotools.check(src)
	sh.run(
		[[
		test -e "$ROOT/usr/lib/libngtcp2_crypto_ossl.so.0"
		test -f "$ROOT/usr/lib/pkgconfig/libngtcp2_crypto_ossl.pc"
		w="$(mktemp -d "$PWD/ngtcp2-test.XXXXXX")"
		cd "$w"
		printf '#include <stdio.h>\n#include <ngtcp2/ngtcp2.h>\nint main(void) { puts(ngtcp2_version(0)->version_str); return 0; }\n' > t.c
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lngtcp2
		test "$(LD_LIBRARY_PATH="$ROOT/usr/lib" ./t)" = "$VER"
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
