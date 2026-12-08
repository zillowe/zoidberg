local version = ZOI.VERSION or "0.24.2"
local sha512 = "daa56178adfc4cc7931fb2810367e531113e07ebadcf51cdf7645281627cb86c028c5bb32a1306d294e79d314ef19ce185dfd8786732d5c81a9f3c870396249c"
-- Upstream publishes no release tarball or signature (Arch Linux builds
-- the git tag and does not check its signature); this is GitHub's archive
-- of the v0.24.2 tag, pinned by hash. The hash matches Gentoo's Manifest
-- (sha512).

metadata({
	name = "tree-sitter-c",
	repo = "core",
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
		URL = "https://github.com/tree-sitter/tree-sitter-c",
	},
}

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"$URL/archive/v$VER.tar.gz" \
			-o "tree-sitter-c-$VER.tar.gz"
		echo "$SHA512  tree-sitter-c-$VER.tar.gz" | sha512sum -c -
		tar -xf "tree-sitter-c-$VER.tar.gz"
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
	cmd(
		[[
		test -e "$ROOT/usr/lib/libtree-sitter-c.so"
		test -L "$ROOT/usr/lib/tree_sitter/c.so"
	]],
		opts
	)
	return true
end
