local version = ZOI.VERSION or "0.8.0"
local sha512 = "d455a8aa231cff85a213945882edb09e6fd3508c5745b30699b1e6a7f862d37eaebe20f54e5cf7e870dc47e801f06fe3ec05fe2b85425517ed244b6f06f72da5"
-- Upstream publishes no release tarball or signature (Arch Linux builds
-- the git tag); this is GitHub's archive of the v0.8.0 tag, pinned by
-- hash. The hash matches Gentoo's Manifest (sha512).

metadata({
	name = "tree-sitter-query",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "TS query grammar for tree-sitter",
	website = "https://github.com/tree-sitter-grammars/tree-sitter-query",
	git = "https://github.com/tree-sitter-grammars/tree-sitter-query",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Steven Sojka, Amaan Qureshi and the tree-sitter-grammars contributors",
		website = "https://github.com/tree-sitter-grammars/tree-sitter-query",
	},
	provides = { "libtree-sitter-query.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libtree-sitter-query.so.15" },
		hints = { pacman = "tree-sitter-query" },
	},
	tags = { "c", "library", "tree-sitter", "parser" },
})

-- As Arch Linux, no required runtime dependencies (the parser uses no
-- libc functions); programs that load it bring the tree-sitter library.
-- The highlighting queries go to /usr/share/tree-sitter.
dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					-- Regenerates the parser from its grammar.
					"zoi:@core/tree-sitter:cli",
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
		URL = "https://github.com/tree-sitter-grammars/tree-sitter-query",
	},
}

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"$URL/archive/v$VER.tar.gz" \
			-o "tree-sitter-query-$VER.tar.gz"
		echo "$SHA512  tree-sitter-query-$VER.tar.gz" | sha512sum -c -
		tar -xf "tree-sitter-query-$VER.tar.gz"
		cd "tree-sitter-query-$VER"
		tree-sitter generate src/grammar.json
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD.
	cmd(
		[[
		cd "tree-sitter-query-$VER"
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
		ln -s /usr/lib/libtree-sitter-query.so "$ROOT/usr/lib/tree_sitter/query.so"
		cd "tree-sitter-query-$VER"
		make DESTDIR="$ROOT" PREFIX=/usr install
		install -Dm644 -t "$ROOT/usr/share/doc/tree-sitter-query" README.md
	]],
		opts
	)

	zlicense("tree-sitter-query-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libtree-sitter-query.so"
		test -e "$ROOT/usr/share/tree-sitter/queries/query/highlights.scm"
		test -L "$ROOT/usr/lib/tree_sitter/query.so"
	]],
		opts
	)
	return true
end
