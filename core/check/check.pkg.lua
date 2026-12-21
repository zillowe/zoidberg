local version = ZOI.VERSION or "0.15.2"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"cf81ca63142f33779df2e3542e049b9034d30bc502a663a4379bbfe85c7ee8fd80ce382583e781651d99fe830895122dab5b6793f87425b571c3927f0ba3b60e"
-- Upstream publishes no signature; this is GitHub's archive of the tag. The
-- hash matches Gentoo's Manifest.

-- The autotools build (as Rocky Linux's library, Arch Linux's info manual
-- and aclocal macro) with the texinfo 7.2 fix Arch applies (patches/), no
-- static library, and upstream's test suite as Rocky Linux runs it. Not
-- built: Arch's and Rocky's extra CMake build, which only adds CMake
-- package files (dependents find check with pkg-config), and the Doxygen
-- reference.

metadata({
	name = "check",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A unit testing framework for C",
	website = "https://libcheck.github.io/check/",
	git = "https://github.com/libcheck/check",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Check developers",
		website = "https://github.com/libcheck/check",
	},
	bins = { "checkmk" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libcheck.so.0" },
		hints = { dnf = "check", pacman = "check" },
	},
	provides = { "libcheck.so" },
	tags = { "c", "library", "testing" },
	sources = {
		{
			url = "https://github.com/libcheck/check/archive/" .. version .. ".tar.gz",
			name = "check-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gawk",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/texinfo",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gawk",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
		},
	},
})

local src = "check-" .. version

function prepare()
	sh.run(
		[[
		cd "$SRC"
		patch -Np1 -i "$PKGLUADIR/patches/0001-fix-texinfo-errors-and-warnings.patch"
		autoreconf -fvi
	]],
		{ SRC = src }
	)
end

function build()
	-- The timeout tests depend on the build machine's speed (Arch Linux and
	-- Rocky Linux leave them out too).
	autotools.configure(src, { "--disable-timeout-tests", "--disable-static" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[rm -f "$ROOT"/usr/lib/*.la "$ROOT/usr/share/info/dir"]])
	zlicense(src .. "/COPYING.LESSER")
end

function test()
	-- Upstream's test suite, as Rocky Linux runs it (check tests itself in
	-- every mode: fork, no fork, and the checkmk translator). Then a suite
	-- built against the staged header and library, with one passing and
	-- one failing test, reports both.
	autotools.check(src)
	sh.run(
		[[
		w="$(mktemp -d "$PWD/check-test.XXXXXX")"
		cd "$w"
		cat > suite.c <<'C'
#include <stdlib.h>
#include <check.h>
START_TEST(passes) { ck_assert_int_eq(2 + 2, 4); }
END_TEST
START_TEST(fails) { ck_assert_str_eq("zoi", "ioz"); }
END_TEST
int main(void)
{
	Suite *s = suite_create("zoi");
	TCase *tc = tcase_create("core");
	tcase_add_test(tc, passes);
	tcase_add_test(tc, fails);
	suite_add_tcase(s, tc);
	SRunner *sr = srunner_create(s);
	srunner_run_all(sr, CK_NORMAL);
	int failed = srunner_ntests_failed(sr);
	srunner_free(sr);
	return failed == 1 ? EXIT_SUCCESS : EXIT_FAILURE;
}
C
		gcc -I"$ROOT/usr/include" suite.c -o suite -L"$ROOT/usr/lib" -lcheck
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./suite | grep -F '50%: Checks: 2, Failures: 1, Errors: 0'
		cd - >/dev/null
		rm -rf "$w"
	]]
	)
	return true
end
