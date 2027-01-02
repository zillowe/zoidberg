local version = ZOI.VERSION or "6.11"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Upstream's release tarball, pinned by hash. Upstream's signature (Adrian
-- Thurston's key, the one Arch Linux lists for 7.x,
-- C3260F001EE3780F1BC3D4F650FE47277DC196FB) is good, but made with SHA-1,
-- which Zoi rejects.
local sha512 =
	"223529a5475d5f7da57e5c3c2c91a99ee98f7833f9a315eac45210a41af31bbef7a0dc6c8f55c9a096e3662089924fdb84e8ff6801c93953db5e52061639f78f"

-- Ragel, the state machine compiler, 6.x series as Alpine Linux, Debian and
-- Gentoo ship it: standalone (Arch Linux packages 7.x, which needs the colm
-- language and builds its manual with TeX; 6.x needs neither), without the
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
