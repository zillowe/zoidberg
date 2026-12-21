local version = ZOI.VERSION or "1.0.22"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Upstream's release tarball (Arch Linux builds the signed git tag). The
-- hash matches Gentoo's Manifest (Alpine Linux pins the .tar.bz2, which
-- upstream does not sign with OpenPGP).
local sha512 =
	"8f392de781f09578d9a32000a4198e8d199ab910743017af3b3c5cae8053f745bcc885a9417fcaffb03b832400d829aef3a93c065bbb77b92598d882b6dcf187"
-- Frank Denis's key, as Arch Linux lists it (the tarball is signed with
-- its signing subkey 0C7983A8FD9A104C623172CB62F25B592B6F76DA).
local signing_key = "54A2B8892CC3D6A597B92B6C210627AABA709FE1"

metadata({
	name = "libsodium",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Modern, portable, easy to use crypto library",
	website = "https://libsodium.org/",
	git = "https://github.com/jedisct1/libsodium",
	license = "ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Frank Denis",
		website = "https://github.com/jedisct1",
	},
	provides = { "libsodium.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libsodium.so.26" },
		hints = { dnf = "libsodium", pacman = "libsodium", apt = "libsodium23" },
	},
	tags = { "c", "library", "cryptography", "security" },
	sources = {
		{
			url = {
				"https://download.libsodium.org/libsodium/releases/libsodium-" .. version .. ".tar.gz",
				"https://github.com/jedisct1/libsodium/releases/download/" .. version .. "-RELEASE/libsodium-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

local src = "libsodium-" .. version

function build()
	-- As Arch Linux (plain ./configure), without the static library.
	autotools.configure(src, { "--disable-static" })
	autotools.as_needed(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's test suite (every primitive against known answers), then
	-- a program built against the staged library: a secretbox round trip.
	autotools.check(src)
	sh.run([[
		test -e "$ROOT/usr/lib/libsodium.so"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libsodium
		w="$(mktemp -d "$PWD/sodium-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <string.h>
#include <sodium.h>
int main(void)
{
	unsigned char key[crypto_secretbox_KEYBYTES], nonce[crypto_secretbox_NONCEBYTES];
	unsigned char c[crypto_secretbox_MACBYTES + 4], m[4];
	if (sodium_init() < 0)
		return 1;
	crypto_secretbox_keygen(key);
	randombytes_buf(nonce, sizeof nonce);
	crypto_secretbox_easy(c, (const unsigned char *)"zoi!", 4, nonce, key);
	if (crypto_secretbox_open_easy(m, c, sizeof c, nonce, key) != 0)
		return 2;
	return memcmp(m, "zoi!", 4) != 0;
}
C
		gcc t.c -o t -I"$ROOT/usr/include" -L"$ROOT/usr/lib" -lsodium
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
