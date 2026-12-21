local version = ZOI.VERSION or "3.5.10"
local sha512 = "49493c3a39e46275140dba404d6f0130a5c9a55523284ac2982954fb4797eeb04ae5bccd01efc86f97444cff2416b3a1f684a664be8d7ca098455d9a741987dd"
-- The hash matches Gentoo's Manifest (sha512).
-- Release signing key (OpenSSL <openssl@openssl.org>; signed by subkey
-- C46ED3F2CBEFDA1FDAADA44264ED7B1DCCE71CB2), matches Arch's validpgpkeys.
local signing_key = "B146647E45A7B33947AB226B2A2C87D161692D40"

-- As Arch Linux's openssl-3: the OpenSSL 3.5 LTS libraries for programs
-- built against them, next to the current OpenSSL (core/openssl). Only the
-- versioned libraries live in /usr/lib; the headers, development links,
-- pkg-config and CMake files and the providers live under openssl-3
-- directories, and the configuration (/etc/ssl) is core/openssl's.
metadata({
	name = "openssl-3",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "The Open Source toolkit for cryptography and Transport Layer Security; Version 3.5 LTS",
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
	provides = { "libcrypto.so", "libssl.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libcrypto.so.3", "libssl.so.3" },
		hints = { dnf = "openssl3-libs", pacman = "openssl-3" },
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
					"zoi:@core/perl",
					-- test() builds a program through the pkg-config files
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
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

function build()
	-- Options follow Arch Linux's PKGBUILD: only the libraries and the
	-- providers are built, into /usr/lib/openssl-3.
	cmd(
		[[
		cd "openssl-$VER"
		./Configure \
			--prefix=/usr \
			--openssldir=/etc/ssl \
			--libdir=lib/openssl-3 \
			shared enable-ktls enable-brotli enable-zlib enable-zstd \
			enable-ec_nistp_64_gcc_128 linux-x86_64 \
			no-docs
		make depend
		make -j"$(nproc)" build_libs
		make -j"$(nproc)" build_modules
	]],
		opts
	)
end

function package()
	-- As Arch Linux: the headers move to /usr/include/openssl-3 and the
	-- versioned libraries to /usr/lib, with the development links, the
	-- pkg-config and CMake files pointing at them. Without static libraries
	-- (makepkg's !staticlibs).
	cmd(
		[=[
		cd "openssl-$VER"
		make DESTDIR="$ROOT" install_dev
		make DESTDIR="$ROOT" install_modules
		find "$ROOT/usr/lib" -name '*.a' -delete

		install -m755 -d "$ROOT/usr/include/openssl-3"
		mv "$ROOT/usr/include/openssl" "$ROOT/usr/include/openssl-3/"
		mv "$ROOT/usr/lib/openssl-3/libcrypto.so.3" "$ROOT/usr/lib/"
		mv "$ROOT/usr/lib/openssl-3/libssl.so.3" "$ROOT/usr/lib/"
		ln -sf ../libssl.so.3 "$ROOT/usr/lib/openssl-3/libssl.so"
		ln -sf ../libcrypto.so.3 "$ROOT/usr/lib/openssl-3/libcrypto.so"
		sed -e 's|/include[[:blank:]]*$|/include/openssl-3|' \
			-i "$ROOT"/usr/lib/openssl-3/pkgconfig/*.pc
		sed -e 's|/include"|/include/openssl-3"|' \
			-i "$ROOT/usr/lib/openssl-3/cmake/OpenSSL/OpenSSLConfig.cmake"
	]=],
		opts
	)

	zlicense("openssl-" .. version .. "/LICENSE.txt")
end

function test()
	-- Arch Linux runs no tests for openssl-3 (only the libraries are built;
	-- core/openssl runs upstream's suite). The staged layout, then a
	-- program built through the openssl-3 pkg-config file: it must get
	-- 3.5's headers and libcrypto.so.3, compute SHA-256, and load the
	-- legacy provider from the staged modules directory for MD4.
	cmd(
		[[
		test -f "$ROOT/usr/lib/libcrypto.so.3"
		test -f "$ROOT/usr/lib/libssl.so.3"
		test -f "$ROOT/usr/lib/openssl-3/ossl-modules/legacy.so"
		test -f "$ROOT/usr/include/openssl-3/openssl/opensslv.h"
		grep -q '/include/openssl-3' "$ROOT/usr/lib/openssl-3/pkgconfig/libcrypto.pc"
		w="$(mktemp -d "$PWD/openssl3-test.XXXXXX")"
		cat > "$w/t.c" <<'C'
#include <string.h>
#include <openssl/crypto.h>
#include <openssl/evp.h>
#include <openssl/provider.h>
static int digest(const char *name, const char *hex)
{
	unsigned char md[EVP_MAX_MD_SIZE];
	unsigned int len, i;
	char out[2 * EVP_MAX_MD_SIZE + 1];
	EVP_MD *m = EVP_MD_fetch(NULL, name, NULL);
	if (!m || !EVP_Digest("abc", 3, md, &len, m, NULL))
		return 0;
	for (i = 0; i < len; i++)
		sprintf(out + 2 * i, "%02x", md[i]);
	EVP_MD_free(m);
	return strcmp(out, hex) == 0;
}
int main(void)
{
	if (OPENSSL_version_major() != 3 || OPENSSL_version_minor() != 5)
		return 1;
	if (!digest("SHA256", "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"))
		return 2;
	if (!OSSL_PROVIDER_load(NULL, "default") || !OSSL_PROVIDER_load(NULL, "legacy"))
		return 3;
	return digest("MD4", "a448017aaf21d8525fc10ae87aa6729d") ? 0 : 4;
}
C
		# A copy of the pkg-config files, pointed at the staged root.
		cp -r "$ROOT/usr/lib/openssl-3/pkgconfig" "$w/pc"
		sed -i "s|^prefix=/usr|prefix=$ROOT/usr|" "$w"/pc/*.pc
		gcc "$w/t.c" -o "$w/t" $(PKG_CONFIG_PATH="$w/pc" pkg-config --cflags --libs libcrypto)
		readelf -d "$w/t" | grep -qF '[libcrypto.so.3]'
		LD_LIBRARY_PATH="$ROOT/usr/lib" OPENSSL_MODULES="$ROOT/usr/lib/openssl-3/ossl-modules" "$w/t"
		rm -rf "$w"
	]],
		opts
	)
	return true
end
