local version = ZOI.VERSION or "8.2.12"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"af175b33f85b4ba9ea5d5fd4f62e96bfafb1582a5159b6c1798bac48893969f2988e95a05666635b6dee9761bdeedbd1d7212cad5fd272a3a07daf4ec2ea5cc4"
-- Upstream publishes no signature (and Arch Linux builds the unsigned git
-- tag). The release tarball is pinned by hash; the hash matches Gentoo's
-- Manifest (sha512).

-- As Arch Linux builds it: the C++ interface, --as-needed linking, the
-- gc(3) manual page, and upstream's tests.

metadata({
	name = "gc",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A garbage collector for C and C++",
	website = "https://www.hboehm.info/gc/",
	git = "https://github.com/bdwgc/bdwgc",
	license = "Boehm-GC AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Hans-J. Boehm, Ivan Maidanski and the bdwgc contributors",
		website = "https://github.com/bdwgc/bdwgc",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libcord.so.1", "libgc.so.1", "libgccpp.so.1", "libgctba.so.1" },
		hints = { dnf = "gc", pacman = "gc" },
	},
	tags = { "c", "library", "garbage-collector" },
	sources = {
		-- The release tarball ships the generated configure, so Arch Linux's
		-- autogen.sh (for its git checkout) is not needed.
		{
			url = "https://github.com/bdwgc/bdwgc/releases/download/v" .. version .. "/gc-" .. version .. ".tar.gz",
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
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
		},
	},
})

local src = "gc-" .. version

function build()
	autotools.configure(src, { "--enable-cplusplus", "--disable-static" })
	autotools.as_needed(src)
	autotools.make(src)
end

function package()
	-- As Arch Linux: the gc(3) manual page from upstream's gc.man, and no
	-- libtool archives (makepkg's !libtool).
	autotools.install(src)
	sh.run(
		[[
		find "$ROOT/usr/lib" -name '*.la' -delete
		mkdir -p "$ROOT/usr/share/man/man3"
		sed 's|GC_MALLOC 1L|gc 3|g' "$SRC/doc/gc.man" > "$ROOT/usr/share/man/man3/gc.3"
		chmod 644 "$ROOT/usr/share/man/man3/gc.3"
	]],
		{ SRC = src }
	)
	-- The license text upstream publishes (the tarball carries it only in
	-- README.md), as Arch Linux installs it.
	zlicense("${pkgluadir}/files/LICENSE.Boehm-GC", "LICENSE")
end

function test()
	-- Upstream's tests, as Arch Linux runs them; then a program built
	-- against the staged library allocates garbage in a loop and the
	-- collector keeps the heap small.
	autotools.check(src)
	sh.run([[
		test -f "$ROOT/usr/lib/pkgconfig/bdw-gc.pc"
		w="$(mktemp -d "$PWD/gc-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdio.h>
#include <gc/gc.h>
int main(void)
{
	GC_INIT();
	for (int i = 0; i < 100000; i++) {
		char *p = GC_MALLOC(1024);
		p[0] = (char)i;
	}
	size_t heap = GC_get_heap_size();
	printf("%zu\n", heap);
	return heap < 50 * 1024 * 1024 ? 0 : 1;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lgc
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
