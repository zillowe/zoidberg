local version = ZOI.VERSION or "1.4.1"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.4.1 tag (upstream signs nothing and publishes
-- no tarball of its own), pinned by the sha512 of Gentoo's Manifest; its
-- BLAKE2b there matches Arch Linux's PKGBUILD.
local sha512 =
	"2f7a826032bedb85473b06684e075d9e57105068c44f21b00217f94a7ebbefaa8700c7bf4675c382060a7b00aceb01c90023fdfbe4024a412e05432b852d6dc2"

-- Minimalistic C client library for Redis and Valkey, which ccache
-- (@main/ccache) uses for its Redis storage backend. Built as Arch Linux
-- builds it: upstream's Makefile, without the TLS library (hiredis_ssl;
-- Arch does not build it either). Upstream's tests need a running Redis
-- or Valkey server, which Zoidberg does not package: test() compiles and
-- runs a program against the staged library that parses a reply without
-- a server. Split into main (the library) and dev (headers, the .so link,
-- the static library and the pkg-config file).

metadata({
	name = "hiredis",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Minimalistic C client library for Redis",
	website = "https://github.com/redis/hiredis",
	git = "https://github.com/redis/hiredis",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Salvatore Sanfilippo, Pieter Noordhuis and the hiredis contributors",
		website = "https://github.com/redis/hiredis",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libhiredis.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	sub_compat = {
		main = {
			libs = { "libhiredis.so.1.4.0" },
			hints = { dnf = "hiredis", pacman = "hiredis", apt = "libhiredis1.1.0" },
		},
	},
	tags = { "c", "library", "redis", "database" },
	sources = {
		{
			url = "https://github.com/redis/hiredis/archive/v" .. version .. "/hiredis-" .. version .. ".tar.gz",
			sha512 = sha512,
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
	test = {
		required = {
			"zoi:@core/pkgconf",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/hiredis",
				},
			},
		},
	},
})

local src = "hiredis-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libhiredis.so",
	"usr/lib/libhiredis.a",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		sh.run([[make -C "$SRC" PREFIX=/usr]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[make -C "$SRC" PREFIX=/usr DESTDIR="$ROOT" install]], { SRC = src })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library's SONAME, then a program built against the
		-- source tree's headers and the staged library parses a reply.
		main = [=[
			lib="$ROOT/usr/lib/libhiredis.so.1.4.0"
			readelf -d "$lib" | grep -q 'SONAME.*libhiredis.so.1.4.0'
			test -L "$ROOT/usr/lib/libhiredis.so.1"
			t="$(mktemp -d "$PWD/hiredis-test.XXXXXX")"
			cat > "$t/reader.c" <<'EOF'
#include <string.h>
#include <hiredis.h>

int main(void) {
	redisReader *r = redisReaderCreate();
	void *reply = NULL;
	const char *in = "*2\r\n$3\r\nzoi\r\n:42\r\n";
	if (r == NULL || redisReaderFeed(r, in, strlen(in)) != REDIS_OK)
		return 1;
	if (redisReaderGetReply(r, &reply) != REDIS_OK || reply == NULL)
		return 2;
	redisReply *rep = reply;
	if (rep->type != REDIS_REPLY_ARRAY || rep->elements != 2)
		return 3;
	if (strcmp(rep->element[0]->str, "zoi") != 0 || rep->element[1]->integer != 42)
		return 4;
	freeReplyObject(reply);
	redisReaderFree(r);
	return 0;
}
EOF
			cc -I"$SRC" -o "$t/reader" "$t/reader.c" "$lib"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$t/reader"
			rm -rf "$t"
		]=],
		dev = [[
			test -f "$ROOT/usr/include/hiredis/hiredis.h"
			test -f "$ROOT/usr/lib/libhiredis.a"
			test "$(readlink "$ROOT/usr/lib/libhiredis.so")" = libhiredis.so.1.4.0
			# The .pc file carries the header's version (1.4.0 for 1.4.1).
			pc="$ROOT/usr/lib/pkgconfig"
			want="$(awk '/define HIREDIS_SONAME/ { print $3 }' "$SRC/hiredis.h")"
			test "$(pkg-config --with-path="$pc" --modversion hiredis)" = "$want"
			pkg-config --with-path="$pc" --libs hiredis | grep -q -- -lhiredis
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
