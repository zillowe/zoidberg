local version = ZOI.VERSION or "2.0.0"
local sha512 = "60d45aad78dca037b766af40bd1b6a37bfc9229b54531e4418d4772357caaf902d9126765895f469c4332ff733f454ca0e4f3dd6203d8611f08ce6991ff8cc43"
-- Upstream publishes no signature or source tarball. This is GitHub's archive
-- of the v2.0.0 tag, pinned by hash; its sha256 matches Arch Linux's.

metadata({
	name = "hyperfine",
	repo = "main",
	version = version,
	revision = "2",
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
	-- Portable: the host provides glibc and the like (their compat tables),
	-- and in user or project scope it goes into the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	tags = { "rust", "cli", "benchmark" },
	sources = {
		{
			url = "https://github.com/sharkdp/hyperfine/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "hyperfine-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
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

-- Where package() stages files: the system root in system scope; in user or
-- project scope the package's store directory (Zoi puts shims in front of
-- the programs there).
local function stage_root()
	if ZOI.scope == "system" then
		return LOCATION.ROOT
	end
	return LOCATION.PKGSTORE
end

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	-- Crates are fetched into the build directory, so the offline build
	-- below finds them.
	cmd(
		[[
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
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	-- As Arch Linux, including the Python analysis scripts.
	cmd(
		[[
		cd "hyperfine-$VER"
		install -Dm755 target/release/hyperfine "$DEST/usr/bin/hyperfine"
		install -Dm755 -t "$DEST/usr/lib/hyperfine/scripts" scripts/*.py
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
	-- The staged hyperfine benchmarks a command (without a shell) and exports
	-- the results as JSON.
	cmd(
		[=[
		H="$ROOT/usr/bin/hyperfine"
		"$H" --version | grep -qF "hyperfine $VER"
		"$H" --runs 3 -N --export-json hyperfine-test.json true >/dev/null
		grep -q '"results"' hyperfine-test.json
		grep -q '"command": "true"' hyperfine-test.json
		rm -f hyperfine-test.json
	]=],
		opts
	)
	return true
end
