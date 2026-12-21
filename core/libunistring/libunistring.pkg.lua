local version = ZOI.VERSION or "1.5"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"cbf6a1ddb8dbdd922d7650c110adef285133c303e69e943fbe240bc988954912f0fc7fbd205feacb3f6b98bda53df07ee2ad4e9ec241b8e78d0c52083a9f5c32"
-- Release signing key (Bruno Haible), from upstream's published keys.
local signing_key = "E0FFBD975397F77A32AB76ECB6301D9E1BBEAC08"

-- As Arch Linux builds it, with upstream's test suite.

metadata({
	name = "libunistring",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Library for manipulating Unicode strings and C strings",
	website = "https://www.gnu.org/software/libunistring/",
	license = "LGPL-3.0-or-later OR GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.fsf.org",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libunistring.so.5" },
		hints = { dnf = "libunistring", pacman = "libunistring" },
	},
	tags = { "c", "library", "unicode" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/libunistring/libunistring-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/libunistring/libunistring-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/libunistring/libunistring-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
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
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

local src = "libunistring-" .. version

function build()
	autotools.configure(src, { "--disable-static" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[
		find "$ROOT/usr/lib" -name '*.la' -delete
		rm -f "$ROOT/usr/share/info/dir"
	]])
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LIB")
end

function test()
	-- Upstream's test suite (Unicode properties, normalisation, case
	-- mapping and line breaking against the Unicode data), as Arch Linux
	-- runs it; then a program built against the staged library counts
	-- characters and upper-cases a German word.
	autotools.check(src)
	sh.run([[
		w="$(mktemp -d "$PWD/libunistring-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdlib.h>
#include <string.h>
#include <unistr.h>
#include <unicase.h>
int main(void)
{
	const uint8_t *s = (const uint8_t *)"Stra\xc3\x9f" "e";
	if (u8_mbsnlen(s, u8_strlen(s)) != 6)
		return 1;
	size_t n;
	uint8_t *up = u8_toupper(s, u8_strlen(s), NULL, NULL, NULL, &n);
	int ok = up && n == 7 && memcmp(up, "STRASSE", 7) == 0;
	free(up);
	return ok ? 0 : 2;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lunistring
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
