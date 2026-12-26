local version = ZOI.VERSION or "0.5.0"
local sha512 = "9b27adee591e2f69c1479195b09a86c9dec2d423cc8ae84ec45a1d0516c1211e05cc764b34e475e77672e495a6bcc76f0907bb3d677afeebc871c513156afe23"
-- Upstream publishes no release tarball or signature (Arch Linux builds
-- the git tag); this is GitHub's archive of the v0.5.0 tag, pinned by
-- hash. The hash matches Gentoo's Manifest (sha512).

metadata({
	name = "lua",
	repo = "core/tree-sitter",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Lua grammar for tree-sitter",
	website = "https://github.com/tree-sitter-grammars/tree-sitter-lua",
	git = "https://github.com/tree-sitter-grammars/tree-sitter-lua",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Munif Tanjim, Amaan Qureshi and the tree-sitter-grammars contributors",
		website = "https://github.com/tree-sitter-grammars/tree-sitter-lua",
	},
	provides = { "libtree-sitter-lua.so" },
	replaces = { "@core/tree-sitter-lua<=0.5.0" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libtree-sitter-lua.so.15" },
		hints = { pacman = "tree-sitter-lua" },
	},
	tags = { "c", "library", "tree-sitter", "parser" },
	sources = {
		{
			url = "https://github.com/tree-sitter-grammars/tree-sitter-lua/archive/v" .. version .. ".tar.gz",
			name = "tree-sitter-lua-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

-- As Arch Linux; programs that load the parser bring the tree-sitter
-- library. The highlighting queries go to /usr/share/tree-sitter.
dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/make",
					-- Regenerates the parser from its grammar.
					"zoi:@core/tree-sitter:cli",
					-- the core library, for test()
					"zoi:@core/tree-sitter",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		optional = {
			"zoi:@core/tree-sitter: core library",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = {
		VER = version,
		URL = "https://github.com/tree-sitter-grammars/tree-sitter-lua",
	},
}

function prepare()
	cmd(
		[[
		cd "tree-sitter-lua-$VER"
		tree-sitter generate src/grammar.json
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD.
	cmd(
		[[
		cd "tree-sitter-lua-$VER"
		make PREFIX=/usr PARSER_URL="$URL"
	]],
		opts
	)
end

function package()
	-- As Arch Linux, the parser is also linked into /usr/lib/tree_sitter,
	-- where Neovim and other programs look for parsers.
	cmd(
		[[
		install -d "$ROOT/usr/lib/tree_sitter"
		ln -s /usr/lib/libtree-sitter-lua.so "$ROOT/usr/lib/tree_sitter/lua.so"
		cd "tree-sitter-lua-$VER"
		make DESTDIR="$ROOT" PREFIX=/usr install
		install -Dm644 -t "$ROOT/usr/share/doc/tree-sitter-lua" README.md
	]],
		opts
	)

	zlicense("tree-sitter-lua-" .. version .. "/LICENSE.md")
end

function test()
	-- The staged files, and a program built against the staged grammar and
	-- the tree-sitter library parsing a snippet: the root node has the
	-- grammar's top-level type and the tree no syntax errors.
	cmd(
		[[
		test -e "$ROOT/usr/lib/libtree-sitter-lua.so"
		test -e "$ROOT/usr/share/tree-sitter/queries/lua/highlights.scm"
		test -L "$ROOT/usr/lib/tree_sitter/lua.so"
		w="$(mktemp -d "$PWD/ts-test.XXXXXX")"
		cat > "$w/t.c" <<'C'
#include <stdio.h>
#include <string.h>
#include <tree_sitter/api.h>
const TSLanguage *LANG(void);
int main(int argc, char **argv)
{
	TSParser *p = ts_parser_new();
	if (!ts_parser_set_language(p, LANG()))
		return 1;
	TSTree *t = ts_parser_parse_string(p, NULL, argv[1], strlen(argv[1]));
	TSNode root = ts_tree_root_node(t);
	if (strcmp(ts_node_type(root), argv[2]) || ts_node_has_error(root)) {
		char *sexp = ts_node_string(root);
		fprintf(stderr, "%s\n", sexp);
		return 2;
	}
	return 0;
}
C
		gcc -DLANG=tree_sitter_lua -I"$ROOT/usr/include" "$w/t.c" -o "$w/tree_sitter_lua" -L"$ROOT/usr/lib" -ltree-sitter-lua -ltree-sitter
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/tree_sitter_lua" "$(printf '%b' 'local zoi = { version = 1 }')" chunk
		rm -rf "$w"
	]],
		opts
	)
	return true
end
