local version = ZOI.VERSION or "1.8.0"
local sh = REQUIRE("sh")
local sha512 =
	"1557a835610ceeb01cf84f0eed009061a45a1277f4256f89cd82150eceddbecad0afa35c6959f4d71c9dab2d33044407fd37e482cc8da9b45e5460fa1beac028"
-- Upstream publishes no release tarball or signature; this is GitHub's
-- archive of the v1.8.0 tag, pinned by hash.

-- As Arch Linux builds it. Upstream's selftests live in the kernel tree
-- and need root (Arch runs none); test() builds a program against the
-- staged library.

metadata({
	name = "libbpf",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Library for loading eBPF programs and reading and manipulating eBPF objects from user-space",
	website = "https://github.com/libbpf/libbpf",
	license = "LGPL-2.1-only OR BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "libbpf contributors",
		website = "https://github.com/libbpf/libbpf",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libbpf.so.1" },
		hints = { dnf = "libbpf", pacman = "libbpf" },
	},
	tags = { "c", "library", "bpf", "kernel" },
	sources = {
		{
			url = "https://github.com/libbpf/libbpf/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "libbpf-" .. version .. ".tar.gz",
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
					"zoi:@core/elfutils:libelf",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/elfutils:libelf",
			"zoi:@core/glibc",
			"zoi:@core/zlib",
		},
	},
})

local src = "libbpf-" .. version

function build()
	sh.run([[make -C "$SRC/src" -j"$(nproc)"]], { SRC = src })
end

function package()
	sh.run([[make -C "$SRC/src" DESTDIR="$ROOT" LIBSUBDIR=lib install]], { SRC = src })
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/LICENSE.BSD-2-Clause")
	zlicense(src .. "/LICENSE.LGPL-2.1-only")
	zdoc(src .. "/README.md")
end

function test()
	-- Nothing here reaches the kernel: the library reports its version,
	-- names program and map types, and rejects an object that is not ELF.
	sh.run(
		[[
		w="$(mktemp -d "$PWD/libbpf-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdio.h>
#include <string.h>
#include <bpf/libbpf.h>
int main(void)
{
	printf("%u.%u\n", libbpf_major_version(), libbpf_minor_version());
	if (strcmp(libbpf_bpf_prog_type_str(BPF_PROG_TYPE_XDP), "xdp"))
		return 1;
	if (strcmp(libbpf_bpf_map_type_str(BPF_MAP_TYPE_HASH), "hash"))
		return 2;
	char junk[64] = "not an ELF object";
	struct bpf_object *o = bpf_object__open_mem(junk, sizeof(junk), NULL);
	return libbpf_get_error(o) ? 0 : 3;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lbpf
		test "$(LD_LIBRARY_PATH="$ROOT/usr/lib" ./t 2>/dev/null)" = "${VER%.*}"
		cd - >/dev/null
		rm -rf "$w"
		test -f "$ROOT/usr/lib/pkgconfig/libbpf.pc"
	]],
		{ VER = version }
	)
	return true
end
