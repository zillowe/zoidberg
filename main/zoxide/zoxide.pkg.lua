local version = ZOI.VERSION or "0.10.0"
local sha512 = "faedbce388703dcf33076ef9dfe705259924ed73862568fc6fca59235da090c67ab72e97aaa523469fd8bc9a244dd9fe00f4cefc7ca3c2dbb169123c1416dca9"
-- Upstream publishes no signature. Arch Linux clones the v0.10.0 tag; this
-- is GitHub's archive of it, pinned by hash. The hash matches Gentoo's
-- Manifest (sha512).

metadata({
	name = "zoxide",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A smarter cd command for your terminal",
	website = "https://github.com/ajeetdsouza/zoxide",
	git = "https://github.com/ajeetdsouza/zoxide",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ajeet D'Souza",
		website = "https://github.com/ajeetdsouza",
	},
	bins = { "zoxide" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "zoxide" },
		hints = { dnf = "zoxide", pacman = "zoxide" },
	},
	tags = { "rust", "cli", "shell", "cd" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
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
		optional = {
			"zoi:@main/fzf: for interactive selection",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	-- Crates are fetched into the build directory, so the offline build
	-- below finds them.
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/ajeetdsouza/zoxide/archive/refs/tags/v$VER.tar.gz" \
			-o "zoxide-$VER.tar.gz"
		echo "$SHA512  zoxide-$VER.tar.gz" | sha512sum -c -
		tar -xf "zoxide-$VER.tar.gz"
		export CARGO_HOME="$PWD/cargo-home"
		cd "zoxide-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD.
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "zoxide-$VER"
		cargo build --frozen --release --all-features
	]],
		opts
	)
end

function package()
	-- The bash completion is installed as `zoxide`, the name bash-completion
	-- loads it by; the Nushell one goes where Arch Linux puts it (zshell()
	-- has no Nushell target).
	cmd(
		[[
		cd "zoxide-$VER"
		install -Dm755 target/release/zoxide "$ROOT/usr/bin/zoxide"
		install -Dm644 contrib/completions/zoxide.bash gen/zoxide
		install -Dm644 contrib/completions/zoxide.nu \
			"$ROOT/usr/share/nushell/vendor/autoload/zoxide.nu"
	]],
		opts
	)

	local src = "zoxide-" .. version
	zshell(src .. "/gen/zoxide", "bash")
	zshell(src .. "/contrib/completions/_zoxide", "zsh")
	zshell(src .. "/contrib/completions/zoxide.fish", "fish")
	zman(src .. "/man/man1")
	zdoc(src .. "/README.md")
	zlicense(src .. "/LICENSE")
end

function test()
	cmd([["$ROOT/usr/bin/zoxide" --version]], opts)
	return true
end
