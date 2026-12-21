local version = ZOI.VERSION or "6.10"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Gentoo's Manifest (SHA512).
-- Upstream's signature (made with Adrian Thurston's key, the one Arch Linux
-- lists for 7.x) is not checked: no published file names that key for 6.10.
local sha512 =
	"6c1fe4f6fa8546ae28b92ccfbae94355ff0d3cea346b9ae8ce4cf6c2bdbeb823e0ccd355332643ea72d3befd533a8b3030ddbf82be7ffa811c2c58cbb01aaa38"

-- Ragel, the state machine compiler, 6.x series as Alpine Linux, Debian and
-- Gentoo ship it: standalone (Arch Linux packages 7.x, which needs the colm
-- language and builds its manual with TeX; 6.10 needs neither), without the
-- LaTeX manual. main/roc-toolkit generates its address parsers with it.

metadata({
	name = "ragel",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Compiles finite state machines from regular languages into executable C, C++, Objective-C, or D code",
	website = "https://www.colm.net/open-source/ragel/",
	git = "https://github.com/adrian-thurston/ragel",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Adrian Thurston",
		website = "https://www.colm.net/",
	},
	bins = { "ragel" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "ragel" },
		hints = { dnf = "ragel", pacman = "ragel", apt = "ragel" },
	},
	tags = { "c++", "compiler", "development", "state-machine" },
	sources = {
		{
			url = "https://www.colm.net/files/ragel/ragel-" .. version .. ".tar.gz",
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
					"zoi:@core/make",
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

local src = "ragel-" .. version

function build()
	autotools.configure(src, { "--disable-manual" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- A small machine compiled to C by the staged ragel, then run.
	sh.run([[
		"$ROOT/usr/bin/ragel" --version | grep -q "version $VER"
		cat > t.rl <<'EOF2'
#include <stdio.h>
#include <string.h>
%%{
	machine num;
	main := [0-9]+ ( '.' [0-9]+ )? ;
}%%
%% write data;
static int ok(const char *p) {
	const char *pe = p + strlen(p);
	int cs;
	%% write init;
	%% write exec;
	return cs >= num_first_final;
}
int main(void) { return ok("6.10") && !ok("6.") ? 0 : 1; }
EOF2
		"$ROOT/usr/bin/ragel" -C t.rl -o t.c
		cc t.c -o t
		./t
		rm t.rl t.c t
	]], { VER = version })
	return true
end
