local version = ZOI.VERSION or "2.4.5"
local sha512 = "8ae45f12a830a815203c98b100c9968c78ed8b8fa57dd5ef88108dfde69dd412b48be1263510d6c515c81e3ebe3d42979ead72fbea4e3229c80d4057a2c49a3c"
-- Upstream publishes no source tarball or signature. This is GitHub's
-- archive of the v2.4.5 tag, pinned by hash.

-- A source build in the extra tier with prebuilt components (Zoidberg
-- guidelines, 3.4), as Arch Linux builds opencode: the TypeScript (the CLI,
-- its terminal UI and the web UI it serves) is built here with Bun, from
-- the dependencies pinned in upstream's bun.lock. These come prebuilt:
--
-- * Embedded in the binary:
--   - the Bun runtime (`bun build --compile`), from @extra/bun;
--   - @opentui/core-linux-x64 0.9.13 (the terminal UI's native core, Zig);
--   - @opencode/pty-linux-x64-gnu 0.6.0 (pseudo-terminals);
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
	local tarball = "opencode-" .. version .. ".tar.gz"
	UTILS.DOWNLOAD(
		"https://github.com/anomalyco/opencode/archive/refs/tags/v" .. version .. ".tar.gz",
		tarball,
		"sha512-" .. sha512
	)
	-- The npm dependencies, exactly as bun.lock pins them, without running
	-- their install scripts (as Arch Linux).
	cmd(
		[[
		tar -xf "opencode-$VER.tar.gz"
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
