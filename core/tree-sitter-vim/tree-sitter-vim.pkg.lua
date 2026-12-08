local version = ZOI.VERSION or "0.8.1"
local sha512 = "8a4c9ed3c3342a42c855b04a2aeeafbe6f4dabed52e8374f969ffd2bc616907ce9cefd955908ac8f04ac3fbbf9664ed6ed3c1bc8808d12c93d9dffac58943f35"
-- Upstream publishes no release tarball or signature (Arch Linux builds
-- the git tag); this is GitHub's archive of the v0.8.1 tag, pinned by
-- hash. The hash matches Gentoo's Manifest (sha512).

metadata({
	name = "tree-sitter-vim",
	repo = "core",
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
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "library", "tree-sitter", "parser" },
})

-- As Arch Linux; programs that load the parser bring the tree-sitter
-- library. The highlighting queries go to /usr/share/tree-sitter.
dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					-- Regenerates the parser from its grammar and builds it
					-- (upstream ships no Makefile).
					"zoi:@core/tree-sitter:cli",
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
		SHA512 = sha512,
		URL = "https://github.com/tree-sitter-grammars/tree-sitter-vim",
	},
}

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"$URL/archive/v$VER.tar.gz" \
			-o "tree-sitter-vim-$VER.tar.gz"
		echo "$SHA512  tree-sitter-vim-$VER.tar.gz" | sha512sum -c -
		tar -xf "tree-sitter-vim-$VER.tar.gz"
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
	cmd(
		[[
		test -e "$ROOT/usr/lib/libtree-sitter-vim.so"
		test -e "$ROOT/usr/share/tree-sitter/queries/vim/highlights.scm"
		test -L "$ROOT/usr/lib/tree_sitter/vim.so"
	]],
		opts
	)
	return true
end
