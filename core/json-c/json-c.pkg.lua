local version = ZOI.VERSION or "0.19"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
local sha512 =
	"e373559ab029deada3a3b350f626d8975ef6ebb7b40d50a8b4d0284323368b13f6976d3611f52e34d0a824134ea6d0519d56041140e5d1911c0fbc1b84167f37"
-- Upstream publishes the release tarball without a signature or checksum;
-- its contents were compared with the json-c-0.19-20260627 tag when this
-- hash was recorded.

-- As Arch Linux builds it, with upstream's tests.

metadata({
	name = "json-c",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "JSON implementation in C",
	website = "https://github.com/json-c/json-c",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "json-c contributors",
		website = "https://github.com/json-c/json-c",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libjson-c.so.5" },
		hints = { dnf = "json-c", pacman = "json-c" },
	},
	tags = { "c", "library", "json" },
	sources = {
		{
			url = "https://s3.amazonaws.com/json-c_releases/releases/json-c-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/ninja",
				},
			},
		},
	},
	test = {
		required = {
			-- test_json_parse_cli.test writes its input bytes with xxd
			"zoi:@core/vim",
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

local src = "json-c-" .. version

function build()
	-- Arch Linux's options (no static library, no RDRAND-seeded hashing,
	-- thread-safe reference counts).
	cmake.configure(src, "build", { "-DBUILD_STATIC_LIBS=OFF", "-DENABLE_RDRAND=OFF", "-DENABLE_THREADING=ON" })
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, as Arch Linux runs them; then a program built
	-- against the staged library parses, edits and serialises JSON.
	cmake.test("build", { "--stop-on-failure" })
	sh.run([[
		w="$(mktemp -d "$PWD/json-c-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdio.h>
#include <json-c/json.h>
int main(void)
{
	json_object *j = json_tokener_parse("{\"a\": [1, 2, 3]}");
	if (!j)
		return 1;
	json_object_object_add(j, "b", json_object_new_string("zoi"));
	puts(json_object_to_json_string_ext(j, JSON_C_TO_STRING_PLAIN));
	json_object_put(j);
	return json_tokener_parse("{bad") == NULL ? 0 : 1;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -ljson-c
		test "$(LD_LIBRARY_PATH="$ROOT/usr/lib" ./t)" = '{"a":[1,2,3],"b":"zoi"}'
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
