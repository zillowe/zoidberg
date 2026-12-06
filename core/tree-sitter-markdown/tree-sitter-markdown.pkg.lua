local version = ZOI.VERSION or "0.5.3"
local sha512 = "d88fb4af8248fc2befe0bdc69d4ad8b3b4bc90e2114a7c8e597c9ccc189f02d776ad8fbf989578eb0ab73c3410dde41732bce6cff2b5614511883439cf67dda5"
-- Upstream publishes no release tarball or signature (Arch Linux builds
-- the git tag); this is GitHub's archive of the v0.5.3 tag, pinned by
-- hash. The hash matches Gentoo's Manifest (sha512).

metadata({
	name = "tree-sitter-markdown",
	repo = "core",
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
})

-- As Arch Linux; programs that load the parsers bring the tree-sitter
-- library.
dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					-- Regenerates the parsers from their grammars.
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
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/tree-sitter-grammars/tree-sitter-markdown/archive/v$VER.tar.gz" \
			-o "tree-sitter-markdown-$VER.tar.gz"
		echo "$SHA512  tree-sitter-markdown-$VER.tar.gz" | sha512sum -c -
		tar -xf "tree-sitter-markdown-$VER.tar.gz"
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
	cmd(
		[[
		test -e "$ROOT/usr/lib/libtree-sitter-markdown.so"
		test -e "$ROOT/usr/lib/libtree-sitter-markdown-inline.so"
		test -L "$ROOT/usr/lib/tree_sitter/markdown.so"
		test -L "$ROOT/usr/lib/tree_sitter/markdown_inline.so"
	]],
		opts
	)
	return true
end
