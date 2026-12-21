-- Upstream versions look like "20260512-3.1"; the recipe uses "_" (as Arch
-- does) and turns it back into "-" for the tarball name.
local version = ZOI.VERSION or "20260512_3.1"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 = "8d6d04f4d50e7f30bf426b009454400d3ad9a840ddf075cc5eabd9a551f325f923c02d56d7b4535820a613ff01c5f77074b6df9e8e83a1f6bb4124dd87133623"
-- Upstream does not sign releases. The tarball's sha256 and b2sum match Arch
-- Linux's .SRCINFO for libedit 20260512_3.1.

local upstream_version = version:gsub("_", "-")

-- As Arch Linux builds it. Upstream has no tests (Arch runs none); test()
-- uses the staged library's history and tokenizer, which need no terminal.

metadata({
	name = "libedit",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Command line editor library providing generic line editing, history, and tokenization functions",
	website = "https://thrysoee.dk/editline/",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jess Thrysoee and the NetBSD Project",
		website = "https://thrysoee.dk/editline/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libedit.so.0" },
		hints = { dnf = "libedit", pacman = "libedit" },
	},
	tags = { "c", "library", "line-editing" },
	sources = {
		{
			url = "https://thrysoee.dk/editline/libedit-" .. upstream_version .. ".tar.gz",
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
					"zoi:@core/gzip",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/ncurses",
		},
	},
})

local src = "libedit-" .. upstream_version

function build()
	autotools.configure(src, { "--disable-static" })
	autotools.make(src, { "V=1" })
end

function package()
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	zlicense(src .. "/COPYING")
	zdoc(src .. "/ChangeLog")
end

function test()
	sh.run([[
		test -f "$ROOT/usr/lib/pkgconfig/libedit.pc"
		w="$(mktemp -d "$PWD/libedit-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdio.h>
#include <string.h>
#include <histedit.h>
int main(void)
{
	HistEvent ev;
	History *h = history_init();
	history(h, &ev, H_SETSIZE, 10);
	history(h, &ev, H_ENTER, "first");
	history(h, &ev, H_ENTER, "second line");
	history(h, &ev, H_GETSIZE);
	if (ev.num != 2)
		return 1;
	history(h, &ev, H_FIRST);
	if (strcmp(ev.str, "second line"))
		return 2;
	history_end(h);

	Tokenizer *t = tok_init(NULL);
	int argc;
	const char **argv;
	tok_str(t, "zoi 'two words' three", &argc, &argv);
	int ok = argc == 3 && strcmp(argv[1], "two words") == 0;
	tok_end(t);
	return ok ? 0 : 3;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -ledit
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
