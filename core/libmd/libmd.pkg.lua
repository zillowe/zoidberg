local version = ZOI.VERSION or "1.3.0"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"bc09299855fe21030fd15fcbf3981105b7c2fd1bc84ad9737a54e593236509d2f5cbef97feb7ec59cd520fbb95793f78c627b120b65b48ba4967fce4a1b47d5a"
-- The hash matches Arch Linux's PKGBUILD and Gentoo's Manifest.
-- Release signing key (Guillem Jover, libmd's maintainer); listed as a valid key by Arch Linux.
local signing_keys = {
	"4F3E74F436050C10F5696574B972BF3EA4AE57A3", -- Guillem Jover, libmd's maintainer
}

-- As Arch Linux builds it, with upstream's tests.
metadata({
	name = "libmd",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Message Digest functions from BSD systems",
	website = "https://www.hadrons.org/software/libmd/",
	git = "https://git.hadrons.org/cgit/libmd.git",
	license = "BSD-3-Clause AND BSD-2-Clause AND ISC AND Beerware AND CC-PDM-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Guillem Jover",
		website = "https://git.hadrons.org/cgit/libmd.git",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libmd.so.0" },
		hints = { dnf = "libmd", pacman = "libmd" },
	},
	provides = { "libmd.so" },
	tags = { "c", "library", "hash" },
	sources = {
		{
			url = {
				"https://libbsd.freedesktop.org/releases/libmd-" .. version .. ".tar.xz",
				"https://archive.hadrons.org/software/libmd/libmd-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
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

local src = "libmd-" .. version

function build()
	autotools.configure(src, { "--disable-static" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[rm -f "$ROOT"/usr/lib/*.la]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (the digests' test vectors), as Arch Linux runs
	-- them; then a program built against the staged library hashes "abc"
	-- with SHA-256.
	autotools.check(src)
	sh.run([[
		w="$(mktemp -d "$PWD/libmd-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdio.h>
#include <sha2.h>
int main(void)
{
	char out[SHA256_DIGEST_STRING_LENGTH];
	puts(SHA256Data((const unsigned char *)"abc", 3, out));
	return 0;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lmd
		test "$(LD_LIBRARY_PATH="$ROOT/usr/lib" ./t)" = ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
