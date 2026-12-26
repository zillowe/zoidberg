local version = ZOI.VERSION or "4.3.0"
local sha512 = "828a7a07f49be854ad1a4f1159d147892e231ac1cb18172bc663affaafb0c0075272dbd6d0bab82d46550551fa4db18acb9ebcc884b4118b8eb7646958bfb8f5"
-- Upstream publishes no release tarball or signature (Arch Linux builds
-- the git tag); this is GitHub's archive of the v4.3.0 tag, pinned by
-- hash. The hash matches Alpine Linux's APKBUILD (sha512).

metadata({
	name = "vimdoc",
	repo = "core/tree-sitter",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Vim help file grammar for tree-sitter",
	website = "https://github.com/neovim/tree-sitter-vimdoc",
	git = "https://github.com/neovim/tree-sitter-vimdoc",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Justin M. Keyes and the Neovim contributors",
		website = "https://github.com/neovim/tree-sitter-vimdoc",
	},
	provides = { "libtree-sitter-vimdoc.so" },
	replaces = { "@core/tree-sitter-vimdoc<=4.3.0" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libtree-sitter-vimdoc.so.4" },
		hints = { pacman = "tree-sitter-vimdoc" },
	},
	tags = { "c", "library", "tree-sitter", "parser" },
	sources = {
		{
			url = "https://github.com/neovim/tree-sitter-vimdoc/archive/v" .. version .. ".tar.gz",
			name = "tree-sitter-vimdoc-" .. version .. ".tar.gz",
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
					-- the core library, for test()
					"zoi:@core/tree-sitter",
					"zoi:@core/make",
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
		URL = "https://github.com/neovim/tree-sitter-vimdoc",
	},
}

function build()
	-- Options follow Arch Linux's PKGBUILD, which builds the parser
	-- upstream generated (so the tree-sitter CLI is not needed).
	cmd(
		[[
		cd "tree-sitter-vimdoc-$VER"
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
		ln -s /usr/lib/libtree-sitter-vimdoc.so "$ROOT/usr/lib/tree_sitter/vimdoc.so"
		cd "tree-sitter-vimdoc-$VER"
		make DESTDIR="$ROOT" PREFIX=/usr install
		install -Dm644 -t "$ROOT/usr/share/doc/tree-sitter-vimdoc" README.md
	]],
		opts
	)

	zlicense("tree-sitter-vimdoc-" .. version .. "/LICENSE")
end

function test()
	-- The staged files, and a program built against the staged grammar and
	-- the tree-sitter library parsing a snippet: the root node has the
	-- grammar's top-level type and the tree no syntax errors.
	cmd(
		[[
		test -e "$ROOT/usr/lib/libtree-sitter-vimdoc.so"
		test -L "$ROOT/usr/lib/tree_sitter/vimdoc.so"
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
		gcc -DLANG=tree_sitter_vimdoc -I"$ROOT/usr/include" "$w/t.c" -o "$w/tree_sitter_vimdoc" -L"$ROOT/usr/lib" -ltree-sitter-vimdoc -ltree-sitter
		# A block ends with an empty line, which $() would drop.
		s="$(printf '*zoi.txt*  Zoi\n\nSome text.\n\n.')"
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/tree_sitter_vimdoc" "${s%.}" help_file
		rm -rf "$w"
	]],
		opts
	)
	return true
end
