local version = ZOI.VERSION or "7.0.2"
local sha512 = "68c663e8d4777714410d9ecdb12357d81e45e3955a3aaa8e5cb97c7ca37cebee0819931c5294b86f1cd635442a208c24a5bd912710fe19b98a77b236509b8b50"
-- Upstream publishes no signatures; this is GitHub's archive of the c-7.0.2
-- tag, pinned by hash. The hash matches Arch Linux's PKGBUILD (b2).

metadata({
	name = "msgpack-c",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "An efficient object serialization library",
	website = "https://msgpack.org/",
	git = "https://github.com/msgpack/msgpack-c",
	license = "BSL-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "FURUHASHI Sadayuki and the msgpack-c contributors",
		website = "https://github.com/msgpack/msgpack-c",
	},
	provides = { "libmsgpack-c.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libmsgpack-c.so.2" },
		hints = { dnf = "msgpack-c", pacman = "msgpack-c" },
	},
	tags = { "c", "library", "msgpack", "serialization" },
	sources = {
		{
			url = "https://github.com/msgpack/msgpack-c/archive/c-" .. version .. ".tar.gz",
			name = "msgpack-c-" .. version .. ".tar.gz",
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
					-- upstream's tests
					"zoi:@core/gtest:dev",
					"zoi:@core/make",
					"zoi:@core/zlib",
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	-- Options follow Arch Linux's PKGBUILD, tests included (GoogleTest and
	-- zlib; they are not installed). Arch's doxygen and graphviz only serve
	-- a documentation target that its package does not build either. The
	-- library directory is set to /usr/lib, which CMake picks on Arch but
	-- not on every build host.
	cmd(
		[[
		cd "msgpack-c-c-$VER"
		cmake -S . -B build \
			-DCMAKE_INSTALL_PREFIX=/usr \
			-DCMAKE_INSTALL_LIBDIR=lib \
			-DCMAKE_BUILD_TYPE=None \
			-Wno-dev \
			-DBUILD_SHARED_LIBS=ON \
			-DMSGPACK_ENABLE_STATIC=OFF \
			-DMSGPACK_BUILD_EXAMPLES=OFF \
			-DMSGPACK_BUILD_TESTS=ON
		cmake --build build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "msgpack-c-c-$VER"
		DESTDIR="$ROOT" cmake --install build
	]],
		opts
	)

	zlicense("msgpack-c-c-" .. version .. "/LICENSE_1_0.txt")
end

function test()
	-- Upstream's tests (Arch Linux's check()), then a program built against
	-- the staged library packs a map and unpacks it.
	cmd(
		[[
		ctest --test-dir "msgpack-c-c-$VER/build" --output-on-failure
		test -e "$ROOT/usr/lib/libmsgpack-c.so"
		test -e "$ROOT/usr/include/msgpack.h"
		w="$(mktemp -d "$PWD/msgpack-test.XXXXXX")"
		cat > "$w/t.c" <<'C'
#include <string.h>
#include <msgpack.h>
int main(void)
{
	msgpack_sbuffer sbuf;
	msgpack_packer pk;
	msgpack_unpacked msg;
	msgpack_sbuffer_init(&sbuf);
	msgpack_packer_init(&pk, &sbuf, msgpack_sbuffer_write);
	msgpack_pack_map(&pk, 1);
	msgpack_pack_str(&pk, 3);
	msgpack_pack_str_body(&pk, "zoi", 3);
	msgpack_pack_int(&pk, -42);
	msgpack_unpacked_init(&msg);
	if (msgpack_unpack_next(&msg, sbuf.data, sbuf.size, NULL) != MSGPACK_UNPACK_SUCCESS)
		return 1;
	msgpack_object o = msg.data;
	if (o.type != MSGPACK_OBJECT_MAP || o.via.map.size != 1)
		return 2;
	msgpack_object_kv kv = o.via.map.ptr[0];
	if (kv.key.via.str.size != 3 || memcmp(kv.key.via.str.ptr, "zoi", 3))
		return 3;
	if (kv.val.type != MSGPACK_OBJECT_NEGATIVE_INTEGER || kv.val.via.i64 != -42)
		return 4;
	msgpack_unpacked_destroy(&msg);
	msgpack_sbuffer_destroy(&sbuf);
	return 0;
}
C
		gcc -I"$ROOT/usr/include" "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -lmsgpack-c
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
		rm -rf "$w"
	]],
		opts
	)
	return true
end
