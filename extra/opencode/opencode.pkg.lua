local version = ZOI.VERSION or "2.7.0"
local sha512 = "9e3ade7b8e09dab7b95274794b8df6a14c3aab8b01ccbb1723dd558d18623189a20fb0a367ee59d9ff2d10aa8d871436da34b034eca84784d6eaa7b9c1372487"
-- Upstream publishes no source tarball or signature. This is GitHub's
-- archive of the release's tag, pinned by hash.

-- A source build in the extra tier with prebuilt components (Zoidberg
-- guidelines, 3.4), as Arch Linux builds opencode: the TypeScript (the CLI,
-- its terminal UI and the web UI it serves) is built here with Bun, from
-- the dependencies pinned in upstream's bun.lock. These come prebuilt:
--
-- * Embedded in the binary:
--   - the Bun runtime (`bun build --compile`), from @extra/bun;
--   - @opentui/core-linux-x64 0.9.18 (the terminal UI's native core, Zig);
--   - @opencode/pty-linux-x64-gnu 0.6.1 (pseudo-terminals);
--   - @parcel/watcher-linux-x64-glibc 2.5.1 (file watching, C++);
--   - @number0/iroh-linux-x64-gnu 1.2.0 (the machine link, Rust);
--   - @ff-labs/fff-bin-linux-x64-gnu 0.10.5 (file search).
-- * Used only while building the web UI, not shipped: esbuild, rolldown,
--   rollup, lightningcss and the oxc parser's native bindings.
--
-- ripgrep is not embedded (--skip-ripgrep); opencode uses @main/ripgrep.
metadata({
	name = "opencode",
	repo = "extra",
	version = version,
	revision = "1",
	-- A compiled Bun program keeps its code after the ELF, which stripping
	-- would destroy.
	debug = { strip = false },
	description = "The open source coding agent",
	website = "https://opencode.ai",
	git = "https://github.com/anomalyco/opencode",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Anomaly and the opencode contributors",
		website = "https://opencode.ai",
	},
	bins = { "opencode" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- Bundles the CLI and builds the web UI.
		tags = {
			["linux-amd64"] = "saas-linux-large-amd64",
			linux = "saas-linux-large-amd64",
		},
	},
	types = { "source" },
	quiet = { "build" },
	-- Not ZoiOS-only: a compiled Bun program, which runs on other systems too. There,
	-- the host provides its ZoiOS-only dependencies (their compat tables).
	tags = { "ai", "agent", "cli", "tui", "coding" },
	sources = {
		{
			url = "https://github.com/anomalyco/opencode/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "opencode-" .. version .. ".tar.gz",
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
					"zoi:@core/git",
					"zoi:@core/gzip",
					"zoi:@core/tar",
					"zoi:@extra/bun",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/curl",
			"zoi:@core/glibc",
			"zoi:@core/tar",
			"zoi:@main/ripgrep",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
-- Bun's package cache stays in the build directory.
local opts = {
	check = true,
	env = {
		VER = version,
		OPENCODE_VERSION = version,
		OPENCODE_CHANNEL = "latest",
		-- As Arch Linux: x64 without AVX2, like @extra/bun.
		OPENCODE_TARGET = "linux-x64-baseline",
	},
}

function prepare()
	-- The npm dependencies, exactly as bun.lock pins them, without running
	-- their install scripts (as Arch Linux).
	cmd(
		[[
		export BUN_INSTALL_CACHE_DIR="$PWD/bun-cache"
		cd "opencode-$VER"
		bun install --frozen-lockfile --ignore-scripts
	]],
		opts
	)
end

function build()
	-- --skip-install: the dependencies are already installed (the script
	-- would also fetch the other platforms' native packages).
	cmd(
		[[
		export BUN_INSTALL_CACHE_DIR="$PWD/bun-cache"
		cd "opencode-$VER/packages/cli"
		bun run ./script/build.ts --skip-install --skip-ripgrep
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "opencode-$VER"
		install -Dm755 "packages/cli/dist/cli-$OPENCODE_TARGET/bin/opencode" \
			"$ROOT/usr/bin/opencode"
		mkdir -p gen
		"$ROOT/usr/bin/opencode" --completions bash > gen/opencode
		"$ROOT/usr/bin/opencode" --completions fish > gen/opencode.fish
		"$ROOT/usr/bin/opencode" --completions zsh > gen/_opencode
	]],
		opts
	)
	local src = "opencode-" .. version
	zshell(src .. "/gen/opencode", "bash")
	zshell(src .. "/gen/opencode.fish", "fish")
	zshell(src .. "/gen/_opencode", "zsh")
	zlicense(src .. "/LICENSE")
end

function test()
	cmd([["$ROOT/usr/bin/opencode" --version | grep -q "$VER"]], opts)
	return true
end
