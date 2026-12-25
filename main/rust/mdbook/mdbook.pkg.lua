local version = ZOI.VERSION or "0.5.4"
-- Upstream publishes no signature; this is GitHub's archive of the tag. The
-- hash matches Arch Linux's sha256sums.
local sha256 = "107614330c35c77d53b6f6ce7826c50eed087650efe5646a4d0a16ca6bf5544b"

-- As Arch Linux: mdBook, which makes HTML books from Markdown (the Rust
-- books, Wayland's protocol book), built with the locked dependencies,
-- with its bash, fish and zsh completions and upstream's tests. The
-- search, highlighting and font assets its HTML renderer embeds are the
-- files upstream ships in the source tree.

metadata({
	name = "mdbook",
	repo = "main/rust",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Create book from markdown files, like Gitbook but implemented in Rust",
	website = "https://rust-lang.github.io/mdBook/",
	git = "https://github.com/rust-lang/mdBook",
	license = "MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Rust project and the mdBook contributors",
		website = "https://github.com/rust-lang/mdBook",
	},
	bins = { "mdbook" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "mdbook" },
		hints = { dnf = "mdbook", pacman = "mdbook" },
	},
	tags = { "rust", "cli", "documentation", "markdown" },
	sources = {
		{
			url = "https://github.com/rust-lang/mdBook/archive/v" .. version .. ".tar.gz",
			name = "mdbook-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/rust",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }
local src = "mdBook-" .. version

function prepare()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "mdBook-$VER"
		# A warning of newer Cargo (missing_lints_inheritance) about this example
		# ends up in the output two tests compare.
		printf '\n[lints]\nworkspace = true\n' >> examples/remove-emphasis/mdbook-remove-emphasis/Cargo.toml
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "mdBook-$VER"
		cargo build --release --frozen
		mkdir -p completions
		target/release/mdbook completions bash > completions/mdbook
		target/release/mdbook completions fish > completions/mdbook.fish
		target/release/mdbook completions zsh > completions/_mdbook
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "mdBook-$VER"
		install -Dm755 target/release/mdbook -t "$ROOT/usr/bin"
		install -Dm644 README.md -t "$ROOT/usr/share/doc/mdbook"
	]],
		opts
	)
	zshell(src .. "/completions/mdbook", "bash")
	zshell(src .. "/completions/mdbook.fish", "fish")
	zshell(src .. "/completions/_mdbook", "zsh")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (Arch Linux's check()), then the staged mdbook
	-- builds a one-chapter book.
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		(cd "mdBook-$VER" && cargo test --frozen)
		"$ROOT/usr/bin/mdbook" --version | grep -qF "$VER"
		w="$(mktemp -d "$PWD/mdbook-test.XXXXXX")"
		mkdir -p "$w/src"
		printf '[book]\ntitle = "Zoi"\n' > "$w/book.toml"
		printf '# Summary\n\n- [Berg](berg.md)\n' > "$w/src/SUMMARY.md"
		printf '# Berg\n\nZoidberg builds packages.\n' > "$w/src/berg.md"
		"$ROOT/usr/bin/mdbook" build "$w"
		grep -q 'Zoidberg builds packages.' "$w/book/berg.html"
		rm -rf "$w"
	]],
		opts
	)
	return true
end
