local version = ZOI.VERSION or "0.15.1"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- Upstream publishes no release tarball of its own, so this is GitHub's
-- archive of the v0.15.1 tag (as Arch Linux and Alpine Linux use for their
-- versions). No distribution had a hash for 0.15.1 yet: it was computed
-- from a download when this recipe was written.
local sha512 =
	"64a16aa06dec73ee259316bea5a130357a26dc9a23f251af75bd3107fd585bcc742e1bf7af62e2d59f66a38fbfbc751d0f63bbba4a57395769a653595e1ce8bf"

-- As Arch Linux builds it (0.14.0 there), with its unit tests (CMocka).
metadata({
	name = "libcbor",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "C library for parsing and generating CBOR, the general-purpose schema-less binary data format",
	website = "https://github.com/PJK/libcbor",
	git = "https://github.com/PJK/libcbor",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Pavel Kalvoda and the libcbor contributors",
		website = "https://github.com/PJK/libcbor",
	},
	provides = { "libcbor.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libcbor.so.0.15" },
		hints = { dnf = "libcbor", pacman = "libcbor" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "cbor", "serialization" },
	sources = {
		{
			url = "https://github.com/PJK/libcbor/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "libcbor-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					-- the unit tests
					"zoi:@core/cmocka",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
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

local src = "libcbor-" .. version

function build()
	-- Arch Linux's options, with the unit tests. The examples are not
	-- installed and are not built either.
	cmake.configure(src, "build", {
		"-Wno-dev",
		"-DBUILD_SHARED_LIBS=ON",
		"-DWITH_EXAMPLES=OFF",
		"-DWITH_TESTS=ON",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE.md")
	zdoc(src .. "/README.md")
	zdoc(src .. "/CHANGELOG.md")
end

function test()
	-- Upstream's unit tests, as Arch Linux runs them; then a program built
	-- against the staged library encodes a map and decodes it back.
	cmake.test("build")
	sh.run([[
		w="$(mktemp -d "$PWD/libcbor-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <cbor.h>
int main(void)
{
	cbor_item_t *m = cbor_new_definite_map(1);
	cbor_map_add(m, (struct cbor_pair){
		.key = cbor_move(cbor_build_string("zoi")),
		.value = cbor_move(cbor_build_uint8(42)) });
	unsigned char *buf;
	size_t size;
	size_t len = cbor_serialize_alloc(m, &buf, &size);
	struct cbor_load_result r;
	cbor_item_t *back = cbor_load(buf, len, &r);
	if (!back || r.error.code != CBOR_ERR_NONE || cbor_map_size(back) != 1)
		return 1;
	struct cbor_pair *p = cbor_map_handle(back);
	int ok = cbor_get_uint8(p[0].value) == 42 &&
		memcmp(cbor_string_handle(p[0].key), "zoi", 3) == 0;
	free(buf);
	cbor_decref(&m);
	cbor_decref(&back);
	return ok ? 0 : 2;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lcbor
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
