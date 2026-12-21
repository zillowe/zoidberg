local version = ZOI.VERSION or "1.44"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512) and Arch Linux's
-- PKGBUILD (sha256); the release is also checked against its signature.
local sha512 =
	"47eefaec33c0e5d58c913108e197939181786a1990ae7610fb98b1445f21fea5a29b6064b6f1f2d732d38b5918f3daf02eb3ade42532b73af923585ec211f718"
-- Simon Josefsson's release key (Arch Linux lists it); 1.44 is signed with
-- its signing subkey.
local signing_key = "B1D2BD1375BECB784CF4F8C4D73CF638C53C06BE"

-- GNU Libidn 1 (Stringprep, Punycode and IDNA 2003; @core/libidn2 is the
-- IDNA 2008 successor), as Arch Linux builds it: the shared library and the
-- idn tool, with upstream's test suite, the manual pages, the Info manual
-- and the tarball's prebuilt API reference installed under gtk-doc (Arch
-- Linux's package()). The Java and C# ports stay off (their defaults).
-- @main/ghostscript uses its SASLprep profile for PDF passwords.

metadata({
	name = "libidn",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Implementation of the Stringprep, Punycode and IDNA 2003 specifications",
	website = "https://www.gnu.org/software/libidn/",
	git = "https://gitlab.com/libidn/libidn",
	-- The library is GPLv2+ or LGPLv3+, the idn tool and tests GPLv3+.
	license = "(GPL-2.0-or-later OR LGPL-3.0-or-later) AND GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Simon Josefsson",
		website = "https://www.gnu.org/software/libidn/",
	},
	bins = { "idn" },
	provides = { "libidn.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libidn.so.12" },
		hints = { dnf = "libidn", pacman = "libidn", apt = "libidn12" },
	},
	tags = { "c", "library", "cli", "idn", "unicode", "dns" },
	sources = {
		{
			url = "https://ftp.gnu.org/gnu/libidn/libidn-" .. version .. ".tar.gz",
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
					"zoi:@core/pkgconf",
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

local src = "libidn-" .. version

function build()
	autotools.configure(src, { "--disable-static" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	-- The API reference from the tarball, as Arch Linux installs it
	-- (gtk-doc no longer builds it, FS#55151).
	sh.run(
		[[
		find "$ROOT/usr/lib" -name '*.la' -delete
		rm -f "$ROOT/usr/share/info/dir"
		install -d "$ROOT/usr/share/gtk-doc/html/libidn"
		cp -r "$SRC"/doc/reference/html/* "$ROOT/usr/share/gtk-doc/html/libidn/"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYINGv2")
	zlicense(src .. "/COPYING.LESSERv3")
end

function test()
	-- Upstream's test suite, as Arch Linux runs it; then the staged idn
	-- tool (Punycode both ways, the SASLprep profile ghostscript uses) and
	-- a program linked against the library.
	autotools.check(src)
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib" LC_ALL=C.UTF-8
		i="$ROOT/usr/bin/idn"
		"$i" --version | grep -qF "$VER"
		test "$(printf 'b\303\274cher.example' | "$i" --quiet -a)" = xn--bcher-kva.example
		test "$("$i" --quiet -u xn--bcher-kva.example)" = "$(printf 'b\303\274cher.example')"
		test "$(printf 'I\302\255X' | "$i" --quiet -s -p SASLprep)" = IX
		cat > t.c <<'EOF'
#include <stringprep.h>
#include <stdlib.h>
#include <string.h>
int main(void) {
	char *out = NULL;
	int ok = stringprep_profile("I\xc2\xadX", &out, "SASLprep", 0) == STRINGPREP_OK
		&& strcmp(out, "IX") == 0;
	free(out);
	return ok ? 0 : 1;
}
EOF
		cc t.c -o t -I"$ROOT/usr/include" -L"$ROOT/usr/lib" -lidn
		./t
		rm t.c t
		test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libidn)" = "$VER"
		ls "$ROOT"/usr/share/man/man1/idn.1* >/dev/null
		ls "$ROOT"/usr/share/info/libidn.info* >/dev/null
		test -s "$ROOT/usr/share/gtk-doc/html/libidn/index.html"
	]],
		{ VER = version }
	)
	return true
end
