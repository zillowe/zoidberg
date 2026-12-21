local version = ZOI.VERSION or "2.0.5"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
local series = string.match(version, "^(%d+%.%d+)")
-- Hashed from the download, whose signature gpg verified with the key
-- below (Arch Linux is at 2.0.4, whose sha512 matched its sha512sums).
local sha512 =
	"adb383eabd89e360c9c7d1521921483312da38ccdbd10a3492ceaa11f38bfb369811a34bc29705e237af4ce0ef0b67bc6f08fb015eb1fe0ae56ad14f33358eae"
-- Release signing key (Andreas Schneider, cmocka's maintainer), as listed
-- by Arch Linux; from keys.openpgp.org.
local signing_key = "8DFF53E18F2ABC8D8F3C92237EE0FC4DCC014E3D"

-- As Arch Linux builds it: the shared library with its unit tests, run as
-- Arch runs them, and no LTO (options=(!lto): cmocka's mock functions are
-- wrapped with the linker's --wrap, which LTO can inline away). Rocky
-- Linux 10's libcmocka is not in its public sources.

metadata({
	name = "cmocka",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Elegant unit testing framework for C with support for mock objects",
	website = "https://cmocka.org/",
	git = "https://git.cryptomilk.org/projects/cmocka.git",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Andreas Schneider and the cmocka contributors",
		website = "https://cmocka.org/",
	},
	provides = { "libcmocka.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libcmocka.so.0" },
		hints = { dnf = "libcmocka", pacman = "cmocka", apt = "libcmocka0" },
	},
	tags = { "c", "library", "testing" },
	sources = {
		{
			url = "https://cmocka.org/files/" .. series .. "/cmocka-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = { signing_key },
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
					"zoi:@core/ninja",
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

local src = "cmocka-" .. version

function build()
	-- Without LTO even where the build flags turn it on (see above).
	cmake.configure(src, "build", {
		"-DUNIT_TESTING=ON",
		"-DCMAKE_INTERPROCEDURAL_OPTIMIZATION=OFF",
		"-DCMAKE_C_FLAGS=-fno-lto",
		"-Wno-dev",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's unit tests, as Arch Linux runs them; then a test with a
	-- mocked function, built against the staged header and library,
	-- passes.
	cmake.test("build")
	sh.run([[
		w="$(mktemp -d "$PWD/cmocka-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdarg.h>
#include <stddef.h>
#include <stdint.h>
#include <setjmp.h>
#include <cmocka.h>
int read_sensor(void)
{
	return mock_type(int);
}
static int doubled(void)
{
	return 2 * read_sensor();
}
static void test_doubled(void **state)
{
	(void)state;
	will_return(read_sensor, 21);
	assert_int_equal(doubled(), 42);
}
int main(void)
{
	const struct CMUnitTest tests[] = { cmocka_unit_test(test_doubled) };
	return cmocka_run_group_tests(tests, NULL, NULL);
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lcmocka
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		test -f "$ROOT/usr/lib/pkgconfig/cmocka.pc"
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
