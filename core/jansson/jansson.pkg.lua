local version = ZOI.VERSION or "2.15.1"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"0ce117ff1108622ce47a671ee27e0362834bcd9665d408f455fc3c6b68816a51d9fffa5e23faf8cefcdb1a9d9be89ad08076afd02530f665d6fa622b6d9f153d"
-- Upstream signs releases (key B5D6953E6D5059ED7ADA0F2FD3657D24D058434C,
-- Petri Lehtinen, Arch's validpgpkeys), but the key is only bound with SHA-1
-- self-signatures, which Zoi's verifier rejects. The signature was checked
-- with gpg when this hash was recorded, and the hash matches Gentoo's
-- Manifest; the pinned hash is the trust anchor.

-- As Arch Linux builds it (with the static library). Arch runs no tests;
-- test() runs upstream's test suite, which the tarball ships.

metadata({
	name = "jansson",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "C library for encoding, decoding and manipulating JSON data",
	website = "https://www.digip.org/jansson/",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Petri Lehtinen",
		website = "https://www.digip.org/jansson/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libjansson.so.4" },
		hints = { dnf = "jansson", pacman = "jansson" },
	},
	tags = { "c", "library", "json" },
	sources = {
		{
			url = "https://github.com/akheron/jansson/releases/download/v" .. version .. "/jansson-" .. version .. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/tar",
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

local src = "jansson-" .. version

function build()
	-- Arch keeps the static library (options=(staticlibs)) and builds it
	-- with fat LTO objects so it stays usable without LTO; so does this.
	sh.run(
		[[
		cd "$SRC"
		CFLAGS="${CFLAGS:-} -ffat-lto-objects" ./configure --prefix=/usr
	]],
		{ SRC = src }
	)
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's test suite (API tests and the JSON test vectors); then a
	-- program built against the staged library parses, edits and dumps a
	-- document.
	autotools.check(src)
	sh.run([[
		w="$(mktemp -d "$PWD/jansson-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdio.h>
#include <stdlib.h>
#include <jansson.h>
int main(void)
{
	json_error_t e;
	json_t *j = json_loads("{\"a\": [1, 2, 3]}", 0, &e);
	if (!j)
		return 1;
	json_object_set_new(j, "b", json_string("zoi"));
	char *s = json_dumps(j, JSON_SORT_KEYS | JSON_COMPACT);
	puts(s);
	free(s);
	json_decref(j);
	return json_loads("{bad", 0, &e) == NULL ? 0 : 1;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -ljansson
		test "$(LD_LIBRARY_PATH="$ROOT/usr/lib" ./t)" = '{"a":[1,2,3],"b":"zoi"}'
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
