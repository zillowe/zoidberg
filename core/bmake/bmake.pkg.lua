local version = ZOI.VERSION or "20261212"
local sh = REQUIRE("sh")
local sha512 =
	"9e17c6eb51f7509bf3a7bd08d84ec856a4daaff96000deb0104552fde1a95f4abf839eda345ebf441cf78966cd38da0b38b8fa48499d11f481ad7026f553348a"
-- Hashed from a download, whose signature gpg verified with the key below
-- (no distribution had this release yet).

-- Upstream signs releases (Simon J. Gerraty, bmake's maintainer, key
-- 7E228507C26D8DC164F531BFBA54C8AF755A2A99; listed as a valid key by Arch
-- Linux), but the signature holds a malformed MPI, which Zoi's verifier
-- (Sequoia) refuses to parse. The pinned hash is the trust anchor.

-- As Arch Linux builds it, with upstream's boot-strap script: bmake, its
-- manual and its library of makefiles (/usr/share/mk, found by default).
-- Rocky Linux does not ship it.

metadata({
	name = "bmake",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Portable version of the NetBSD make build tool",
	website = "https://www.crufty.net/help/sjg/bmake.html",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Simon J. Gerraty",
		website = "https://www.crufty.net/help/sjg/bmake.html",
	},
	bins = { "bmake" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "bmake" },
		hints = { dnf = "bmake", pacman = "bmake" },
	},
	tags = { "c", "build-tool", "make" },
	sources = {
		{
			url = "https://www.crufty.net/ftp/pub/sjg/bmake-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- The unit tests boot-strap runs (varname-dot-make-jobs) use bc.
					"zoi:@core/bc",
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

function build()
	-- boot-strap's build step also runs upstream's unit tests with the
	-- new bmake, and stops when one fails (as Arch Linux builds it).
	sh.run([[cd bmake && ./boot-strap --prefix=/usr op=build]])
end

function package()
	-- Installed unstripped (an empty STRIP_FLAG, read from the
	-- environment), so its debugging information goes to the debug
	-- package when Zoi strips it.
	sh.run([[cd bmake && STRIP_FLAG= ./boot-strap --install-destdir="$ROOT" --prefix=/usr op=install]])
	zlicense("bmake/LICENSE")
end

function test()
	-- The unit tests ran in build(). The staged bmake runs a makefile with
	-- its own syntax (.for loops, variable modifiers) and builds a program
	-- with the staged library of makefiles (prog.mk).
	sh.run([[
		b="$ROOT/usr/bin/bmake"
		mk="$ROOT/usr/share/mk"
		test -f "$mk/sys.mk"
		w="$(mktemp -d "$PWD/bmake-test.XXXXXX")"
		cd "$w"
		cat > Makefile <<'MK'
WORDS= alpha beta gamma
all:
.for w in ${WORDS:Mb*:tu}
	@echo ${w}
.endfor
MK
		test "$("$b" -m "$mk")" = BETA
		mkdir prog
		cat > prog/hello.c <<'C'
#include <stdio.h>
int main(void) { puts("hello from bmake"); return 0; }
C
		cat > prog/Makefile <<'MK'
PROG= hello
MAN=
.include <prog.mk>
MK
		"$b" -m "$mk" -C prog
		test "$(prog/hello)" = "hello from bmake"
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
