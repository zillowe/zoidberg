local version = ZOI.VERSION or "3.8.2"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"d4d23af6671406e97257892f90651b67f2ab95219831372be032190b7156c10a3435d457857e677445df8b2327aacccc15344acbbc3808a6f332a93cce23b444"
-- Upstream signs releases (key 7DF84374B1EE1F9764BBE25D0DDCAA3278D5264E, Akim Demaille),
-- but the key is only bound with SHA-1 self-signatures, which Zoi's
-- verifier rejects. The signature was checked with gpg when this hash was
-- recorded; the pinned hash is the trust anchor.

-- As Arch Linux builds it: its patch from upstream's list fixing the GLR
-- C++ skeleton (glr2.cc), which lost a stack's lookahead flags when it
-- restored a deleted stack (patches/, Arch's), fat LTO objects so liby.a
-- also links without LTO, and upstream's test suite. One package with yacc, as Arch:
-- Rocky Linux splits off liby.a and the translations, and leaves yacc to
-- byacc.

metadata({
	name = "bison",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "The GNU general-purpose parser generator",
	website = "https://www.gnu.org/software/bison/bison.html",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.fsf.org",
	},
	bins = { "bison", "yacc" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "bison" },
		hints = { dnf = "bison", pacman = "bison" },
	},
	tags = { "c", "build-tool", "parser" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/bison/bison-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/bison/bison-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/bison/bison-" .. version .. ".tar.xz",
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
					-- gcc's C++ compiler also builds the C++ tests.
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/m4",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/gettext",
			"zoi:@core/glibc",
			"zoi:@core/m4",
		},
	},
})

local src = "bison-" .. version

function prepare()
	sh.run([[cd "$SRC" && patch -Np1 -i "$PKGLUADIR/patches/glr2.patch"]], { SRC = src })
end

function build()
	-- bison 3.8.2's bundled gnulib predates glibc declaring
	-- posix_spawn_file_actions_addchdir (as a redirect to the _np symbol),
	-- so its link test fails and gnulib declares the function again with a
	-- conflicting type: configure is told what glibc provides. Fat LTO
	-- objects as Arch Linux, so liby.a also links without LTO.
	sh.run(
		[[
		cd "$SRC"
		ac_cv_func_posix_spawn_file_actions_addchdir=yes \
		gl_cv_func_posix_spawn_works=yes \
		CFLAGS="${CFLAGS:-} -ffat-lto-objects" \
		./configure --prefix=/usr --datadir=/usr/share
	]],
		{ SRC = src }
	)
	autotools.make(src)
end

function package()
	autotools.install(src)
	-- As Rocky Linux: the info tools keep the directory file.
	sh.run([[rm -f "$ROOT/usr/share/info/dir"]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's test suite (as Arch Linux and Rocky Linux run it), then
	-- the staged bison makes a parser that the compiler builds and that
	-- evaluates an expression. BISON_PKGDATADIR points it at its staged
	-- skeletons.
	autotools.check(src)
	sh.run(
		[[
		export BISON_PKGDATADIR="$ROOT/usr/share/bison"
		"$ROOT/usr/bin/bison" --version | grep -F "$VER"
		w="$(mktemp -d "$PWD/bison-test.XXXXXX")"
		cd "$w"
		cat > calc.y <<'Y'
%{
#include <stdio.h>
#include <ctype.h>
int yylex(void);
void yyerror(const char *s) { fprintf(stderr, "%s\n", s); }
%}
%token NUM
%left '+' '-'
%left '*'
%%
line: expr '\n' { printf("%d\n", $1); } ;
expr: expr '+' expr { $$ = $1 + $3; }
    | expr '-' expr { $$ = $1 - $3; }
    | expr '*' expr { $$ = $1 * $3; }
    | NUM ;
%%
int yylex(void)
{
	int c = getchar();
	if (isdigit(c)) {
		ungetc(c, stdin);
		if (scanf("%d", &yylval) != 1)
			return 0;
		return NUM;
	}
	return c == EOF ? 0 : c;
}
int main(void) { return yyparse(); }
Y
		"$ROOT/usr/bin/bison" -o calc.c calc.y
		gcc calc.c -o calc
		test "$(printf '2+3*4-1\n' | ./calc)" = 13
		"$ROOT/usr/bin/yacc" -o calc2.c calc.y
		test -f "$ROOT/usr/lib/liby.a"
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
