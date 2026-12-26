local version = ZOI.VERSION or "0.5.4"
local sha512 = "bebb0d7c1009962d2e168e1b29dfc45a9dcb24b62b4127d010e857e08d414e441627c6f1d41347d23e32d625541dc509f9e0bc19705818292e683f5fd10ffb0c"
-- Upstream publishes no release tarball or signature (Arch Linux builds
-- the git tag); this is GitHub's archive of the v0.5.4 tag, pinned by
-- hash. Hashed from a download: no distribution had this version yet.

metadata({
	name = "markdown",
	repo = "core/tree-sitter",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Markdown grammar for tree-sitter",
	website = "https://github.com/tree-sitter-grammars/tree-sitter-markdown",
	git = "https://github.com/tree-sitter-grammars/tree-sitter-markdown",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Matthias Deiml and the tree-sitter-grammars contributors",
		website = "https://github.com/tree-sitter-grammars/tree-sitter-markdown",
	},
	provides = { "libtree-sitter-markdown.so", "libtree-sitter-markdown-inline.so" },
	replaces = { "@core/tree-sitter-markdown<=0.5.4" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libtree-sitter-markdown-inline.so.14.0", "libtree-sitter-markdown.so.14.0" },
		hints = { pacman = "tree-sitter-markdown" },
	},
	tags = { "c", "library", "tree-sitter", "parser" },
	sources = {
		{
			url = "https://github.com/tree-sitter-grammars/tree-sitter-markdown/archive/v" .. version .. ".tar.gz",
			name = "tree-sitter-markdown-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

-- As Arch Linux; programs that load the parsers bring the tree-sitter
-- library.
dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/make",
					-- Regenerates the parsers from their grammars.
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
local opts = { check = true, env = { VER = version } }

function prepare()
	cmd(
		[[
		cd "tree-sitter-markdown-$VER/tree-sitter-markdown"
		tree-sitter generate src/grammar.json
		cd ../tree-sitter-markdown-inline
		tree-sitter generate src/grammar.json
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD. Both parsers (block and inline)
	-- are built. The library directory is set to /usr/lib, which CMake
	-- picks on Arch but not on every build host.
	cmd(
		[[
		cmake \
			-B build \
			-S "tree-sitter-markdown-$VER" \
			-Wno-dev \
			-DCMAKE_BUILD_TYPE=None \
			-DCMAKE_INSTALL_PREFIX=/usr \
			-DCMAKE_INSTALL_LIBDIR=lib
		cmake --build build
	]],
		opts
	)
end

function package()
	-- As Arch Linux, the parsers are also linked into /usr/lib/tree_sitter,
	-- where Neovim and other programs look for parsers.
	cmd(
		[[
		install -d "$ROOT/usr/lib/tree_sitter"
		ln -s /usr/lib/libtree-sitter-markdown.so \
			"$ROOT/usr/lib/tree_sitter/markdown.so"
		ln -s /usr/lib/libtree-sitter-markdown-inline.so \
			"$ROOT/usr/lib/tree_sitter/markdown_inline.so"
		DESTDIR="$ROOT" cmake --install build
		install -Dm644 -t "$ROOT/usr/share/doc/tree-sitter-markdown" \
			"tree-sitter-markdown-$VER/README.md"
	]],
		opts
	)

	zlicense("tree-sitter-markdown-" .. version .. "/LICENSE")
end

function test()
	-- The staged files, and a program built against the staged grammar and
	-- the tree-sitter library parsing a snippet: the root node has the
	-- grammar's top-level type and the tree no syntax errors.
	cmd(
		[[
		test -e "$ROOT/usr/lib/libtree-sitter-markdown.so"
		test -e "$ROOT/usr/lib/libtree-sitter-markdown-inline.so"
		test -L "$ROOT/usr/lib/tree_sitter/markdown.so"
		test -L "$ROOT/usr/lib/tree_sitter/markdown_inline.so"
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
		gcc -DLANG=tree_sitter_markdown -I"$ROOT/usr/include" "$w/t.c" -o "$w/tree_sitter_markdown" -L"$ROOT/usr/lib" -ltree-sitter-markdown -ltree-sitter
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/tree_sitter_markdown" "$(printf '%b' '# Zoi\n\nSome text.\n')" document
		gcc -DLANG=tree_sitter_markdown_inline -I"$ROOT/usr/include" "$w/t.c" -o "$w/tree_sitter_markdown_inline" -L"$ROOT/usr/lib" -ltree-sitter-markdown-inline -ltree-sitter
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/tree_sitter_markdown_inline" "$(printf '%b' 'Some *zoi* text')" inline
		rm -rf "$w"
	]],
		opts
	)
	return true
end
