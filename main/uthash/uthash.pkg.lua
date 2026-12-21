local version = ZOI.VERSION or "2.3.0"
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; matches Alpine Linux's sha512sums.
-- Upstream publishes no signature.
local sha512 =
	"3b01f1074790fb242900411cb16eb82c1a9afcf58e3196a0f4611d9d7ef94690ad38c0a500e7783d3efa20328aa8d6ab14f246be63b3b3d385502ba2b6b2a294"

-- As Arch Linux: the headers (uthash.h, utlist.h, utarray.h, utstring.h,
-- utringbuffer.h, utstack.h) in /usr/include. xcb-imdkit builds with them.

metadata({
	name = "uthash",
	repo = "main",
	version = version,
	revision = "1",
	description = "C preprocessor implementations of a hash table and a linked list",
	website = "https://troydhanson.github.io/uthash/",
	git = "https://github.com/troydhanson/uthash",
	license = "BSD-1-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Troy D. Hanson",
		website = "https://troydhanson.github.io/uthash/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/include/uthash.h" },
		hints = { dnf = "uthash-devel", pacman = "uthash" },
	},
	tags = { "c", "library", "header-only", "hash-table" },
	sources = {
		{
			url = "https://github.com/troydhanson/uthash/archive/v" .. version .. ".tar.gz",
			name = "uthash-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	test = {
		required = {
			"zoi:@core/gcc",
		},
	},
})

local src = "uthash-" .. version

function package()
	sh.run(
		[[
		install -d "$ROOT/usr/include"
		install -m644 "$SRC"/src/*.h "$ROOT/usr/include/"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- A program using the staged uthash.h adds, finds and counts entries.
	sh.run([=[
		test -f "$ROOT/usr/include/utlist.h"
		w="$(mktemp -d "$PWD/uthash-test.XXXXXX")"
		cat > "$w/t.c" <<'EOF'
#include <stdlib.h>
#include <uthash.h>
struct item { int id; UT_hash_handle hh; };
int main(void) {
	struct item *items = NULL, *found = NULL;
	for (int i = 0; i < 10; i++) {
		struct item *it = malloc(sizeof *it);
		it->id = i;
		HASH_ADD_INT(items, id, it);
	}
	int key = 7;
	HASH_FIND_INT(items, &key, found);
	return (found && found->id == 7 && HASH_COUNT(items) == 10) ? 0 : 1;
}
EOF
		gcc -std=c99 -I"$ROOT/usr/include" -o "$w/t" "$w/t.c"
		"$w/t"
		rm -rf "$w"
	]=])
	return true
end
