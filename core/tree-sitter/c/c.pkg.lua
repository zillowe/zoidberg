local version = ZOI.VERSION or "0.24.2"
local sha512 = "daa56178adfc4cc7931fb2810367e531113e07ebadcf51cdf7645281627cb86c028c5bb32a1306d294e79d314ef19ce185dfd8786732d5c81a9f3c870396249c"
-- Upstream publishes no release tarball or signature (Arch Linux builds
-- the git tag and does not check its signature); this is GitHub's archive
-- of the v0.24.2 tag, pinned by hash. The hash matches Gentoo's Manifest
-- (sha512).

metadata({
	name = "c",
	repo = "core/tree-sitter",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C grammar for tree-sitter",
	website = "https://github.com/tree-sitter/tree-sitter-c",
	git = "https://github.com/tree-sitter/tree-sitter-c",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Max Brunsfeld, Amaan Qureshi and the tree-sitter contributors",
		website = "https://github.com/tree-sitter/tree-sitter-c",
	},
	provides = { "libtree-sitter-c.so" },
	replaces = { "@core/tree-sitter-c<=0.24.2" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libtree-sitter-c.so.15" },
		hints = { pacman = "tree-sitter-c" },
	},
	tags = { "c", "library", "tree-sitter", "parser" },
	sources = {
		{
			url = "https://github.com/tree-sitter/tree-sitter-c/archive/v" .. version .. ".tar.gz",
			name = "tree-sitter-c-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

-- As Arch Linux, no required runtime dependencies (the parser uses no
-- libc functions); programs that load it bring the tree-sitter library.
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
		URL = "https://github.com/tree-sitter/tree-sitter-c",
	},
}

function prepare()
	cmd(
		[[
		cd "tree-sitter-c-$VER"
		tree-sitter generate src/grammar.json
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD.
	cmd(
		[[
		cd "tree-sitter-c-$VER"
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
		ln -s /usr/lib/libtree-sitter-c.so "$ROOT/usr/lib/tree_sitter/c.so"
		cd "tree-sitter-c-$VER"
		make DESTDIR="$ROOT" PREFIX=/usr install
		install -Dm644 -t "$ROOT/usr/share/doc/tree-sitter-c" README.md
	]],
		opts
	)

	zlicense("tree-sitter-c-" .. version .. "/LICENSE")
end

function test()
	-- The staged files, and a program built against the staged grammar and
	-- the tree-sitter library parsing a snippet: the root node has the
	-- grammar's top-level type and the tree no syntax errors.
	cmd(
		[[
		test -e "$ROOT/usr/lib/libtree-sitter-c.so"
		test -L "$ROOT/usr/lib/tree_sitter/c.so"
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
		gcc -DLANG=tree_sitter_c -I"$ROOT/usr/include" "$w/t.c" -o "$w/tree_sitter_c" -L"$ROOT/usr/lib" -ltree-sitter-c -ltree-sitter
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/tree_sitter_c" "$(printf '%b' 'int zoi(void) { return 42; }')" translation_unit
		rm -rf "$w"
	]],
		opts
	)
	return true
end
