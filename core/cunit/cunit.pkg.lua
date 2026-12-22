-- Upstream calls this release 2.1-3; Zoi's versions cannot contain "-"
-- (it separates the revision), so it is 2.1.3, as Arch Linux and Alpine
-- Linux name it too.
local version = ZOI.VERSION or "2.1.3"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball on SourceForge, unsigned. The hash matches
-- Arch Linux's PKGBUILD and Alpine Linux's APKBUILD.
local sha512 =
	"547b417109332446dfab8fda17bf4ccd2da841dc93f824dc90a20635bcf1fb80fb2176500d8a0906940f3f3d3e2f77b2d70a71090c9ab84ad9af43f3582bc487"
local upstream = version:gsub("%.(%d+)$", "-%1")

-- Built as Arch Linux builds it: the build system regenerated (the
-- tarball's is from 2010), with the automated (XML), basic and console
-- interfaces and upstream's self test, but without the static library,
-- and with the documentation in /usr/share/doc/CUnit as Arch moves it.

metadata({
	name = "cunit",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Lightweight unit testing framework for C",
	website = "https://cunit.sourceforge.net/",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Anil Kumar, Jerry St.Clair and the CUnit contributors",
		website = "https://cunit.sourceforge.net/",
	},
	provides = { "libcunit.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libcunit.so.1" },
		hints = { dnf = "CUnit", pacman = "cunit", apt = "libcunit1" },
	},
	tags = { "c", "library", "testing", "unit-testing" },
	sources = {
		{
			url = "https://downloads.sourceforge.net/project/cunit/CUnit/" .. upstream .. "/CUnit-" .. upstream .. ".tar.bz2",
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
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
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

local src = "CUnit-" .. upstream

function prepare()
	-- As Arch Linux: the build system regenerated.
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			libtoolize --force --copy
			aclocal
			autoheader
			automake --add-missing --include-deps --copy
			autoconf
		]],
			{ SRC = src }
		)
	end)
end

function build()
	autotools.configure(src, {
		"--enable-automated",
		"--enable-basic",
		"--enable-console",
		"--enable-test",
		"--enable-shared",
		"--disable-static",
	})
	autotools.as_needed(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	-- As Arch Linux: the documentation from /usr/doc into /usr/share/doc,
	-- and without the XSL/DTD samples in /usr/share/CUnit.
	sh.run([[
		find "$ROOT/usr/lib" -name '*.la' -delete
		rm -r "$ROOT/usr/share/CUnit"
		test ! -e "$ROOT/usr/share/doc"
		mv "$ROOT/usr/doc" "$ROOT/usr/share/"
		test -d "$ROOT/usr/share/doc/CUnit"
	]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's self test (as Arch Linux runs it), then a suite built
	-- against the staged library and run with the basic interface.
	sh.run(
		[[
		cd "$SRC/CUnit/Sources/Test"
		./test_cunit
		cd - >/dev/null
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" cunit
		w="$(mktemp -d "$PWD/cunit-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <CUnit/Basic.h>
static void adds(void) { CU_ASSERT_EQUAL(2 + 2, 4); }
int main(void)
{
	CU_pSuite s;
	if (CU_initialize_registry() != CUE_SUCCESS)
		return 1;
	s = CU_add_suite("zoi", NULL, NULL);
	CU_add_test(s, "adds", adds);
	CU_basic_set_mode(CU_BRM_VERBOSE);
	CU_basic_run_tests();
	if (CU_get_number_of_tests_run() != 1 || CU_get_number_of_failures() != 0)
		return 2;
	CU_cleanup_registry();
	return 0;
}
C
		gcc t.c -o t -I"$ROOT/usr/include" -L"$ROOT/usr/lib" -lcunit
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ SRC = src }
	)
	return true
end
