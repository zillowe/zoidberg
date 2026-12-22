local version = ZOI.VERSION or "63"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
local sha512 =
	"0aede2f2dbb70e6ee855743045d423a0f399c6361f84813be5b912ca84b4dfe40013857b91390d9b156f8bc53067582ea66e6c7de339f4b0fb7436b10143a059"
-- Upstream publishes no signature; this is GitHub's archive of the r63 tag,
-- pinned by hash. Arch Linux, Gentoo and Alpine Linux were still on r62
-- when it was recorded, so the hash is from the downloaded archive.

-- As Arch Linux builds it. Upstream's test scripts are not wired into the
-- build (Arch runs none); test() parses a file with both libraries.

metadata({
	name = "libinih",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A simple .INI file parser written in C",
	website = "https://github.com/benhoyt/inih",
	git = "https://github.com/benhoyt/inih",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ben Hoyt",
		website = "https://github.com/benhoyt",
	},
	provides = { "libinih.so", "libINIReader.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libINIReader.so.0", "libinih.so.0" },
		hints = { dnf = "inih-cpp inih", pacman = "libinih" },
	},
	tags = { "c", "library", "ini", "parser" },
	sources = {
		-- The archive unpacks to inih-r<version>.
		{
			url = "https://github.com/benhoyt/inih/archive/r" .. version .. ".tar.gz",
			name = "inih-" .. version .. ".tar.gz",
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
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

local src = "inih-r" .. version

function build()
	-- Options follow Arch Linux's PKGBUILD: shared libraries, installed
	-- with their pkg-config files, and the C++ INIReader. The meson
	-- module's plain build type, as arch-meson (the recipe used meson's
	-- release type, whose -O3 replaced the registry's flags).
	meson.setup(src, "build", {
		"-Ddefault_library=shared",
		"-Ddistro_install=true",
		"-Dwith_INIReader=true",
	})
	meson.compile("build")
end

function package()
	meson.install("build")
	zdoc(src .. "/README.md")
	zlicense(src .. "/LICENSE.txt")
end

function test()
	sh.run([[
		w="$(mktemp -d "$PWD/inih-test.XXXXXX")"
		cd "$w"
		printf '[server]\nport = 8080\nname = zoi ; a comment\n' > t.ini
		cat > c.c <<'C'
#include <stdio.h>
#include <string.h>
#include <ini.h>
static int seen;
static int h(void *u, const char *s, const char *n, const char *v)
{
	if (!strcmp(s, "server") && !strcmp(n, "port") && !strcmp(v, "8080"))
		seen++;
	return 1;
}
int main(void) { return ini_parse("t.ini", h, NULL) == 0 && seen == 1 ? 0 : 1; }
C
		cat > cxx.cpp <<'CPP'
#include <INIReader.h>
int main()
{
	INIReader r("t.ini");
	return r.ParseError() == 0 && r.GetInteger("server", "port", 0) == 8080 &&
		r.Get("server", "name", "") == "zoi" ? 0 : 1;
}
CPP
		gcc -I"$ROOT/usr/include" c.c -o c -L"$ROOT/usr/lib" -linih
		g++ -I"$ROOT/usr/include" cxx.cpp -o cxx -L"$ROOT/usr/lib" -lINIReader -linih
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		./c
		./cxx
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
