local version = ZOI.VERSION or "2.0.0"
local sha512 = "60d45aad78dca037b766af40bd1b6a37bfc9229b54531e4418d4772357caaf902d9126765895f469c4332ff733f454ca0e4f3dd6203d8611f08ce6991ff8cc43"
-- Upstream publishes no signature or source tarball. This is GitHub's archive
-- of the v2.0.0 tag, pinned by hash; its sha256 matches Arch Linux's.

metadata({
	name = "hyperfine",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A command-line benchmarking tool",
	website = "https://github.com/sharkdp/hyperfine",
	git = "https://github.com/sharkdp/hyperfine",
	license = "MIT OR Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Peter and the hyperfine contributors",
		website = "https://github.com/sharkdp/hyperfine",
	},
	bins = { "hyperfine" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "hyperfine" },
		hints = { dnf = "hyperfine", pacman = "hyperfine" },
	},
	tags = { "rust", "cli", "benchmark" },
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
			"zoi:@core/python: run the analysis scripts in /usr/lib/hyperfine/scripts",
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
			"https://github.com/sharkdp/hyperfine/archive/refs/tags/v$VER.tar.gz" \
			-o "hyperfine-$VER.tar.gz"
		echo "$SHA512  hyperfine-$VER.tar.gz" | sha512sum -c -
		tar -xf "hyperfine-$VER.tar.gz"
		export CARGO_HOME="$PWD/cargo-home"
		cd "hyperfine-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	-- build.rs writes the shell completions into the build's OUT_DIR; they
	-- are copied out under the names the shells load them by.
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "hyperfine-$VER"
		cargo build --release --locked --offline
		mkdir -p gen
		out=$(dirname "$(find target/release/build -path '*/out/hyperfine.bash' | head -n 1)")
		cp "$out/hyperfine.bash" gen/hyperfine
		cp "$out/hyperfine.fish" gen/hyperfine.fish
		cp "$out/_hyperfine" gen/_hyperfine
	]],
		opts
	)
end

function package()
	-- As Arch Linux, including the Python analysis scripts.
	cmd(
		[[
		cd "hyperfine-$VER"
		install -Dm755 target/release/hyperfine "$ROOT/usr/bin/hyperfine"
		install -Dm755 -t "$ROOT/usr/lib/hyperfine/scripts" scripts/*.py
	]],
		opts
	)

	local src = "hyperfine-" .. version
	zshell(src .. "/gen/hyperfine", "bash")
	zshell(src .. "/gen/hyperfine.fish", "fish")
	zshell(src .. "/gen/_hyperfine", "zsh")
	zman(src .. "/doc/hyperfine.1")
	zlicense(src .. "/LICENSE-MIT")
	zlicense(src .. "/LICENSE-APACHE")
end

function test()
	cmd([["$ROOT/usr/bin/hyperfine" --version]], opts)
	return true
end
