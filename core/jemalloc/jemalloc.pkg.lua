local version = ZOI.VERSION or "5.4.0"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"a6771bdc3f066fc458d4723cee3018b445b966a96013074b6aa5ee685e9991ca8a20473ee069c9f4b5912b1ed74a705b059f5c19b4e57c3035d428f055b4d7fd"
-- Upstream publishes no signature. Arch Linux builds the 5.4.0 git tag; this
-- is upstream's release tarball of that tag (it adds the VERSION file the
-- tag's configure reads), pinned by hash. The hash matches Gentoo's Manifest.

-- As Arch Linux builds it (heap profiling on), with upstream's tests.

metadata({
	name = "jemalloc",
	repo = "core",
	version = version,
	-- As in Arch Linux, whose earlier jemalloc versions had a larger number.
	epoch = 1,
	revision = "2",
	debug = { sub_package = true },
	description = "General-purpose scalable concurrent malloc implementation",
	website = "https://jemalloc.net/",
	git = "https://github.com/jemalloc/jemalloc",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jason Evans and the jemalloc contributors",
		website = "https://github.com/jemalloc/jemalloc",
	},
	bins = { "jemalloc-config", "jemalloc.sh", "jeprof" },
	provides = { "libjemalloc.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libjemalloc.so.2" },
		hints = { dnf = "jemalloc", pacman = "jemalloc" },
	},
	tags = { "c", "library", "memory-allocator" },
	sources = {
		{
			url = "https://github.com/jemalloc/jemalloc/releases/download/" .. version .. "/jemalloc-" .. version .. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- autoconf for autoreconf, as Arch Linux runs it
					"zoi:@core/autoconf",
					"zoi:@core/gcc",
					"zoi:@core/make",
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
		optional = {
			"zoi:@core/perl: for jeprof",
		},
	},
})

local src = "jemalloc-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -fi]], { SRC = src })
	end)
end

function build()
	-- Arch Linux's options.
	autotools.configure(src, { "--enable-prof", "--enable-autogen", "--disable-static" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's unit, integration and stress tests, as Arch Linux runs
	-- them; then a program allocates through the staged library, which
	-- reports itself through mallctl, and an unchanged program runs with it
	-- preloaded.
	autotools.check(src)
	sh.run(
		[[
		"$ROOT/usr/bin/jemalloc-config" --version | grep -qF "$VER"
		w="$(mktemp -d "$PWD/jemalloc-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdio.h>
#include <stdlib.h>
#include <jemalloc/jemalloc.h>
int main(void)
{
	const char *v;
	size_t len = sizeof(v);
	void *p = malloc(1 << 20);
	if (!p || mallctl("version", &v, &len, NULL, 0))
		return 1;
	free(p);
	printf("%.5s\n", v);
	return 0;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -ljemalloc
		test "$(LD_LIBRARY_PATH="$ROOT/usr/lib" ./t)" = "$VER"
		MALLOC_CONF=stats_print:true LD_PRELOAD="$ROOT/usr/lib/libjemalloc.so.2" /bin/true 2>&1 | grep -q 'jemalloc statistics'
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
