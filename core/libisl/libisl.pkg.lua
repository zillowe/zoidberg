local version = ZOI.VERSION or "0.28"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- isl releases are not signed. This hash matches Gentoo's Manifest, and the
-- file's BLAKE2b matches Arch Linux's b2sums for the same release.
local sha512 =
	"fa43fe01d62b5a0c4962ec07b06b51143c5781b615de58d76e00e829a8cb35201130db5b1d467773be49e9ecf8f87a8641646c32a852ac6ce53f5add76e4d11a"

-- As Arch Linux builds it, with upstream's test suite. Arch runs it and
-- ignores failures (`make check || true`); here a failure fails test().
metadata({
	name = "libisl",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "Library for manipulating sets and relations of integer points bounded by linear constraints",
	website = "https://libisl.sourceforge.io",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Sven Verdoolaege",
		website = "https://libisl.sourceforge.io",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libisl.so.23" },
		hints = { pacman = "libisl" },
	},
	provides = { "isl" },
	tags = { "c", "library", "math", "compiler" },
	sources = {
		{
			-- libisl.sourceforge.io rejects some CI networks; fall back to the
			-- SourceForge download mirrors.
			url = {
				"https://libisl.sourceforge.io/isl-" .. version .. ".tar.xz",
				"https://downloads.sourceforge.net/project/libisl/isl-" .. version .. ".tar.xz",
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
					-- Arch packaging assumes the base-devel group
					"zoi:@core/gcc",
					"zoi:@core/gmp",
					"zoi:@core/make",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/gmp",
		},
	},
})

local src = "isl-" .. version

function build()
	autotools.configure(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	-- As Arch Linux: the gdb pretty printers where gdb auto-loads them.
	sh.run([[
		find "$ROOT/usr/lib" -name '*.la' -delete
		install -dm755 "$ROOT/usr/share/gdb/auto-load/usr/lib/"
		mv "$ROOT"/usr/lib/libisl.so.*-gdb.py "$ROOT/usr/share/gdb/auto-load/usr/lib/"
	]])
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's test suite; then a program built against the staged
	-- library intersects two integer sets and checks the result.
	autotools.check(src)
	sh.run([[
		w="$(mktemp -d "$PWD/isl-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <isl/ctx.h>
#include <isl/set.h>
int main(void)
{
	isl_ctx *ctx = isl_ctx_alloc();
	isl_set *a = isl_set_read_from_str(ctx, "{ [i] : 0 <= i <= 10 }");
	isl_set *b = isl_set_read_from_str(ctx, "{ [i] : 5 <= i <= 20 }");
	isl_set *want = isl_set_read_from_str(ctx, "{ [i] : 5 <= i <= 10 }");
	isl_set *got = isl_set_intersect(a, b);
	int ok = isl_set_is_equal(got, want) == isl_bool_true;
	isl_set_free(got);
	isl_set_free(want);
	isl_ctx_free(ctx);
	return ok ? 0 : 1;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lisl -lgmp
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
