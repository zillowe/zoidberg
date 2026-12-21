local version = ZOI.VERSION or "2.7.0"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball, unsigned. The hash matches Alpine Linux's
-- APKBUILD (and Gentoo's Manifest).
local sha512 =
	"8ff5465c9c335ea08ebb0d4a06569c991b9dc4661b63e10da6b123b882e7375e82291d6b883c2644902d68071a29ccc880dae8229447cebe710c910b54496c1d"

-- The JavaScript engine polkit evaluates its authorization rules with.
-- Built as Arch Linux builds it: the shared libraries (libduktape and the
-- debug-enabled libduktaped) from upstream's Makefile.sharedlibrary, with
-- fast integers, and no command line interpreter.

metadata({
	name = "duktape",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Embeddable JavaScript engine",
	website = "https://duktape.org/",
	git = "https://github.com/svaarala/duktape",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Sami Vaarala and the Duktape contributors",
		website = "https://duktape.org/",
	},
	provides = { "libduktape.so", "libduktaped.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libduktape.so.207" },
		hints = { dnf = "duktape", pacman = "duktape", apt = "libduktape207" },
	},
	tags = { "c", "library", "javascript", "interpreter" },
	sources = {
		{
			-- Upstream's download page, then the same file attached to the
			-- GitHub release.
			url = {
				"https://duktape.org/duktape-" .. version .. ".tar.xz",
				"https://github.com/svaarala/duktape/releases/download/v" .. version .. "/duktape-" .. version .. ".tar.xz",
			},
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
					"zoi:@core/sed",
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

local src = "duktape-" .. version

function prepare()
	-- As Arch Linux: fast integer arithmetic (tools/configure.py, which
	-- would set it, needs Python 2), and the libm the library uses linked
	-- in.
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			sed -i 's/^#undef DUK_USE_FASTINT$/#define DUK_USE_FASTINT/' src/duk_config.h
			grep -q '^#define DUK_USE_FASTINT$' src/duk_config.h
			sed -i 's/duktape\.c/& -lm/' Makefile.sharedlibrary
		]],
			{ SRC = src }
		)
	end)
end

function build()
	sh.run([[make -C "$SRC" -f Makefile.sharedlibrary INSTALL_PREFIX=/usr]], { SRC = src })
end

function package()
	sh.run(
		[[make -C "$SRC" -f Makefile.sharedlibrary INSTALL_PREFIX=/usr DESTDIR="$ROOT" install]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE.txt")
	zdoc(src .. "/AUTHORS.rst")
end

function test()
	-- The release tarball has no test suite. A program built against the
	-- staged library evaluates JavaScript (with integer arithmetic) and
	-- reads the result back; and the library links libm.
	sh.run([[
		readelf -d "$ROOT/usr/lib/libduktape.so" | grep -q 'libm\.so'
		test -f "$ROOT/usr/include/duk_config.h"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" duktape
		w="$(mktemp -d "$PWD/duktape-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <string.h>
#include <duktape.h>
int main(void)
{
	duk_context *ctx = duk_create_heap_default();
	int ok;
	if (!ctx)
		return 1;
	duk_eval_string(ctx, "[1, 2, 3].map(function (x) { return x * 7; }).join('-') + ':' + Math.sqrt(16)");
	ok = strcmp(duk_get_string(ctx, -1), "7-14-21:4") == 0;
	duk_destroy_heap(ctx);
	return ok ? 0 : 2;
}
C
		gcc t.c -o t -I"$ROOT/usr/include" -L"$ROOT/usr/lib" -lduktape
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
