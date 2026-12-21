local version = ZOI.VERSION or "2.7.22"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"1e9f592fa84fa688cd19eb1a874bb871dba15b24a7f171cd17333843fdb60ea390a2acb72341f86419cc67b617edcb6abe493ba31af64a47be6a725fc9a2ea20"
-- Release signing key (Flex Releases), published with every upstream release
-- and in the release announcement.
local signing_key = "56D664C70CC2364CF5164914B7DFE8BB6C241FED"

-- As Arch Linux builds it: --as-needed linking, lex as a link to flex, and
-- upstream's test suite. Rocky Linux's patch is for 2.6.4.

metadata({
	name = "flex",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A tool for generating text-scanning programs",
	website = "https://github.com/westes/flex",
	license = "BSD-3-Clause-flex",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Flex Project",
		website = "https://github.com/westes/flex",
	},
	bins = { "flex", "flex++", "lex" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libfl.so.2" },
		hints = { dnf = "libfl2", pacman = "flex" },
	},
	tags = { "c", "build-tool", "lexer" },
	sources = {
		{
			url = "https://github.com/westes/flex/releases/download/v" .. version .. "/flex-" .. version .. ".tar.gz",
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
					"zoi:@core/diffutils",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/m4",
					"zoi:@core/make",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
			"zoi:@core/m4",
		},
	},
})

local src = "flex-" .. version

function build()
	autotools.configure(src, {})
	autotools.as_needed(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[
		ln -sf flex "$ROOT/usr/bin/lex"
		rm -f "$ROOT/usr/share/info/dir"
		find "$ROOT/usr/lib" -name '*.la' -delete
	]])
	zlicense(src .. "/COPYING", "license.txt")
end

function test()
	-- Upstream's test suite, as Arch Linux runs it; then the staged flex
	-- (and lex) makes a scanner that counts words.
	-- yyinput_eof_c99.l uses its yywrap() before declaring it, an error
	-- since GCC 14.
	autotools.check(src, { "CFLAGS=-g -O2 -Wno-error=implicit-function-declaration" })
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/flex" --version | grep -F "$VER"
		w="$(mktemp -d "$PWD/flex-test.XXXXXX")"
		cd "$w"
		cat > words.l <<'L'
%option noyywrap
%{
int words = 0;
%}
%%
[A-Za-z]+ { words++; }
.|\n ;
%%
int main(void) { yylex(); printf("%d\n", words); return 0; }
L
		"$ROOT/usr/bin/lex" -o words.c words.l
		gcc words.c -o words
		test "$(printf 'zoi builds flex, twice.\n' | ./words)" = 4
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
