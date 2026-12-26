local version = ZOI.VERSION or "0.8.1"
local sha512 = "8a4c9ed3c3342a42c855b04a2aeeafbe6f4dabed52e8374f969ffd2bc616907ce9cefd955908ac8f04ac3fbbf9664ed6ed3c1bc8808d12c93d9dffac58943f35"
-- Upstream publishes no release tarball or signature (Arch Linux builds
-- the git tag); this is GitHub's archive of the v0.8.1 tag, pinned by
-- hash. The hash matches Gentoo's Manifest (sha512).

metadata({
	name = "vim",
	repo = "core/tree-sitter",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Vimscript grammar for tree-sitter",
	website = "https://github.com/tree-sitter-grammars/tree-sitter-vim",
	git = "https://github.com/tree-sitter-grammars/tree-sitter-vim",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Thomas Vigouroux and the tree-sitter-grammars contributors",
		website = "https://github.com/tree-sitter-grammars/tree-sitter-vim",
	},
	provides = { "libtree-sitter-vim.so" },
	replaces = { "@core/tree-sitter-vim<=0.8.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "library", "tree-sitter", "parser" },
	sources = {
		{
			url = "https://github.com/tree-sitter-grammars/tree-sitter-vim/archive/v" .. version .. ".tar.gz",
			name = "tree-sitter-vim-" .. version .. ".tar.gz",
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
					-- Regenerates the parser from its grammar and builds it
					-- (upstream ships no Makefile).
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
		URL = "https://github.com/tree-sitter-grammars/tree-sitter-vim",
	},
}

function prepare()
	cmd(
		[[
		cd "tree-sitter-vim-$VER"
		tree-sitter generate src/grammar.json
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD.
	cmd(
		[[
		cd "tree-sitter-vim-$VER"
		tree-sitter build --output libtree-sitter-vim.so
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
		ln -s /usr/lib/libtree-sitter-vim.so "$ROOT/usr/lib/tree_sitter/vim.so"
		cd "tree-sitter-vim-$VER"
		install -Dm755 -t "$ROOT/usr/lib" libtree-sitter-vim.so
		install -Dm644 -t "$ROOT/usr/share/doc/tree-sitter-vim" README.md
		install -Dm644 -t "$ROOT/usr/share/tree-sitter/queries/vim" queries/vim/*.scm
	]],
		opts
	)

	zlicense("tree-sitter-vim-" .. version .. "/LICENSE")
end

function test()
	-- The staged files, and a program built against the staged grammar and
	-- the tree-sitter library parsing a snippet: the root node has the
	-- grammar's top-level type and the tree no syntax errors.
	cmd(
		[[
		test -e "$ROOT/usr/lib/libtree-sitter-vim.so"
		test -e "$ROOT/usr/share/tree-sitter/queries/vim/highlights.scm"
		test -L "$ROOT/usr/lib/tree_sitter/vim.so"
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
		gcc -DLANG=tree_sitter_vim -I"$ROOT/usr/include" "$w/t.c" -o "$w/tree_sitter_vim" -L"$ROOT/usr/lib" -ltree-sitter-vim -ltree-sitter
		# The grammar needs the final newline, which $() would drop.
		s="$(printf 'let g:zoi = 1\n.')"
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/tree_sitter_vim" "${s%.}" script_file
		rm -rf "$w"
	]],
		opts
	)
	return true
end
