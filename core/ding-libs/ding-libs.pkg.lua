local version = ZOI.VERSION or "0.7.0"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"1eae405b475c5863bffa759b7a1ed999f488eb8ca960608010b4d6b0bd15d6290d8f56fbf4e558db9eb571635088474f65a347fb9c67979a20a250b21a516624"
-- The hash matches Fedora's sources (sha512) for the same release asset.
-- Release signing key (Alexey Tikhonov), the one Arch Linux lists.
local signing_key = "930201AAB42DD1947210B7838D7326351A726211"

-- As Arch Linux builds it, with the API documentation and upstream's test
-- suite. One package, as Arch: Rocky Linux (0.6.2) ships each library and
-- its headers on their own.

metadata({
	name = "ding-libs",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = '"DING is not GNU" helper libraries for SSSD and FreeIPA',
	website = "https://github.com/SSSD/ding-libs",
	git = "https://github.com/SSSD/ding-libs",
	-- The libraries are LGPL-3.0-or-later; the build system and tests are
	-- GPL-3.0-or-later.
	license = "GPL-3.0-or-later AND LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The SSSD project",
		website = "https://github.com/SSSD/ding-libs",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libdhash.so.1", "libini_config.so.8" },
		hints = { dnf = "libdhash libini_config", pacman = "ding-libs" },
	},
	tags = { "c", "library", "config" },
	sources = {
		{
			url = "https://github.com/SSSD/ding-libs/releases/download/" .. version .. "/ding-libs-" .. version .. ".tar.gz",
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
					"zoi:@core/check",
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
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

local src = "ding-libs-" .. version

function build()
	autotools.configure(src, { "--disable-static" })
	autotools.make(src, { "all", "docs" })
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LESSER")
end

function test()
	-- Upstream's test suite, as Arch Linux runs it (in its build); then a
	-- program built against the staged dhash stores and finds a value.
	autotools.check(src)
	sh.run([[
		test -f "$ROOT/usr/lib/pkgconfig/ini_config.pc"
		w="$(mktemp -d "$PWD/ding-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdio.h>
#include <dhash.h>
int main(void)
{
	hash_table_t *t;
	hash_key_t k = { .type = HASH_KEY_STRING, .str = "zoi" };
	hash_value_t v = { .type = HASH_VALUE_INT, .i = 42 }, out;
	if (hash_create(8, &t, NULL, NULL) != HASH_SUCCESS)
		return 1;
	if (hash_enter(t, &k, &v) != HASH_SUCCESS)
		return 2;
	if (hash_lookup(t, &k, &out) != HASH_SUCCESS || out.i != 42)
		return 3;
	hash_destroy(t);
	return 0;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -ldhash
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
