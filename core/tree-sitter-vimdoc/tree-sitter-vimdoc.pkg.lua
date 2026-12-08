local version = ZOI.VERSION or "4.3.0"
local sha512 = "828a7a07f49be854ad1a4f1159d147892e231ac1cb18172bc663affaafb0c0075272dbd6d0bab82d46550551fa4db18acb9ebcc884b4118b8eb7646958bfb8f5"
-- Upstream publishes no release tarball or signature (Arch Linux builds
-- the git tag); this is GitHub's archive of the v4.3.0 tag, pinned by
-- hash. The hash matches Alpine Linux's APKBUILD (sha512).

metadata({
	name = "tree-sitter-vimdoc",
	repo = "core",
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
})

-- As Arch Linux, no required runtime dependencies (the parser uses no
-- libc functions); programs that load it bring the tree-sitter library.
dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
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
		SHA512 = sha512,
		URL = "https://github.com/neovim/tree-sitter-vimdoc",
	},
}

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"$URL/archive/v$VER.tar.gz" \
			-o "tree-sitter-vimdoc-$VER.tar.gz"
		echo "$SHA512  tree-sitter-vimdoc-$VER.tar.gz" | sha512sum -c -
		tar -xf "tree-sitter-vimdoc-$VER.tar.gz"
	]],
		opts
	)
end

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
	cmd(
		[[
		test -e "$ROOT/usr/lib/libtree-sitter-vimdoc.so"
		test -L "$ROOT/usr/lib/tree_sitter/vimdoc.so"
	]],
		opts
	)
	return true
end
