local version = ZOI.VERSION or "2.7.0"
local sha512 = "9e3ade7b8e09dab7b95274794b8df6a14c3aab8b01ccbb1723dd558d18623189a20fb0a367ee59d9ff2d10aa8d871436da34b034eca84784d6eaa7b9c1372487"
-- Upstream publishes no source tarball or signature. This is GitHub's
-- archive of the release's tag, pinned by hash.

-- A source build in the extra tier with prebuilt components (Zoidberg
-- guidelines, 3.4), as Arch Linux builds opencode: the TypeScript (the CLI
-- and its terminal UI) is built here with Bun, from the dependencies pinned
-- in upstream's bun.lock, and the web UI it serves (packages/desktop/apps/web,
-- Rust compiled to WebAssembly) by files/build-web.sh, from the crates
-- pinned in its Cargo.lock files. Only wasm-bindgen and the crates released
-- with it are moved to the version of @main/rust/wasm-bindgen, which has to
-- be the same. Rust's standard library for wasm32-unknown-unknown is built
-- here from @core/rust:src, as for @extra/fluxer. These come prebuilt:
--
-- * Embedded in the binary:
--   - the Bun runtime (`bun build --compile`), from @extra/bun;
--   - @opentui/core-linux-x64 0.9.18 (the terminal UI's native core, Zig);
--   - @opencode/pty-linux-x64-gnu 0.6.1 (pseudo-terminals);
--   - @parcel/watcher-linux-x64-glibc 2.5.1 (file watching, C++);
--   - @number0/iroh-linux-x64-gnu 1.2.0 (the machine link, Rust);
--   - @ff-labs/fff-bin-linux-x64-gnu 0.10.5 (file search);
--   - highlights.wasm (the web UI's syntax highlighting), which upstream's
--     Rune repository has as a built file.
--
-- ripgrep is not embedded (--skip-ripgrep); opencode uses @main/ripgrep.
-- The web UI's terminal is Ghostty's terminal library, built with Zig
-- (@core/zig) from the source opencode pins in packages/desktop/crates/
-- terminal/build_support.rs; the hash is the one it has there.
local ghostty_commit = "83fb95624b0439ee660c2679b43b38c8b63769cd"
local ghostty_sha256 = "ed57ae9b95581c88f2614e976c1d3f146c02d443a3c26139200eb9de6e645eb4"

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
		-- Bundles the CLI and compiles the web UI (Rust).
		tags = {
			["linux-amd64"] = "saas-linux-xlarge-amd64",
			linux = "saas-linux-xlarge-amd64",
		},
		timeout = "3h",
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
		{
			url = "https://tip.files.ghostty.org/" .. ghostty_commit .. "/libghostty-vt-source.tar.gz",
			sha256 = ghostty_sha256,
			extract = "ghostty",
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/coreutils",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/git",
					"zoi:@core/grep",
					"zoi:@core/gzip",
					"zoi:@core/llvm:lld",
					"zoi:@core/rust",
					"zoi:@core/rust:src",
					"zoi:@core/sed",
					"zoi:@core/tar",
					"zoi:@core/zig",
					"zoi:@extra/bun",
					"zoi:@main/rust/wasm-bindgen",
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
	test = {
		required = {
			"zoi:@core/curl",
			"zoi:@core/diffutils",
			"zoi:@core/grep",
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
		-- The web UI's.
		OPENCODE_RUNE_BUILD_CHANNEL = "stable",
		OPENCODE_RUNE_VERSION = version,
		GHOSTTY = ghostty_commit,
	},
}

-- The shell prelude of the steps that use cargo: its caches, and the
-- wrapper that gives wasm32 compilations their standard library.
local cargo_env = [[
	w="$PWD"
	export CARGO_HOME="$w/cargo-home"
	export ZOI_WASM_SYSROOT="$w/wasm-sysroot"
	export RUSTC_WRAPPER="$w/tools/rustc-wasm-sysroot"
	rust_src=/usr/lib/rustlib/src/rust/library
	wasm=wasm32-unknown-unknown
	# Where crates/terminal/build.rs takes Ghostty's source and the Zig
	# packages it needs from.
	export GHOSTTY_SOURCE_DIR="$(dirname "$(echo "$w"/ghostty/*/build.zig)")"
	export GHOSTTY_VT_CACHE_DIR="$w/ghostty-vt"
]]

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
	-- The web UI's crates, with wasm-bindgen's at the version of the
	-- program, those of the wasm32 standard library, and the Zig packages
	-- Ghostty needs with the options crates/terminal/build.rs gives it.
	cmd(
		cargo_env
			.. [[
		install -Dm755 "$PKGLUADIR/files/rustc-wasm-sysroot.sh" tools/rustc-wasm-sysroot
		# The standard library it points to is not there yet.
		unset RUSTC_WRAPPER
		host="$(rustc -vV | sed -n 's/^host: //p')"
		cd "opencode-$VER/packages/desktop"
		bindgen="$(wasm-bindgen --version)"
		sed -i "s/^wasm-bindgen = .*/wasm-bindgen = \"=${bindgen#* }\"/" apps/web/Cargo.toml
		grep -qx "wasm-bindgen = \"=${bindgen#* }\"" apps/web/Cargo.toml
		cargo update -p wasm-bindgen -p js-sys -p web-sys -p wasm-bindgen-futures
		cargo fetch --locked --target "$host" --target "$wasm"
		for dir in "$CARGO_HOME"/git/checkouts/rune-*/*/tools/{mermaid,spell}-wasm tools/terminal-wasm; do
			cargo fetch --locked --target "$wasm" --manifest-path "$dir/Cargo.toml"
		done
		RUSTC_BOOTSTRAP=1 cargo fetch --locked --manifest-path "$rust_src/sysroot/Cargo.toml"
		grep -q "GHOSTTY_COMMIT: &str = \"$GHOSTTY\"" crates/terminal/build_support.rs
		cd "$GHOSTTY_SOURCE_DIR"
		ZIG_GLOBAL_CACHE_DIR="$GHOSTTY_VT_CACHE_DIR/zig-pkg-cache" zig build --fetch \
			-Demit-lib-vt=true -Doptimize=ReleaseSmall -Dsimd=false -Dtarget=wasm32-freestanding \
			-Dcpu=baseline -Dapp-runtime=none -Demit-xcframework=false -Demit-themes=false
	]],
		opts
	)
end

function build()
	-- A sysroot with the wasm32 standard library, built as Rust's bootstrap
	-- builds it, next to the system's host one; then the web UI.
	cmd(
		cargo_env
			.. [[
		host="$(rustc -vV | sed -n 's/^host: //p')"
		lib="$ZOI_WASM_SYSROOT/lib/rustlib/$wasm/lib"
		export WASM_LIB="$lib"
		mkdir -p "$lib"
		ln -sfn "$(rustc --print sysroot)/lib/rustlib/$host" "$ZOI_WASM_SYSROOT/lib/rustlib/$host"
		RUSTC_BOOTSTRAP=1 __CARGO_DEFAULT_LIB_METADATA=zoi RUSTFLAGS=-Zforce-unstable-if-unmarked \
			cargo build --locked --offline --profile dist --features backtrace \
			--target "$wasm" --target-dir "$w/wasm-std" \
			--manifest-path "$rust_src/sysroot/Cargo.toml" \
			--message-format=json-render-diagnostics > wasm-std.json
		# cargo's messages name every library it built.
		bun -e '
			const { copyFileSync, readFileSync } = require("node:fs");
			for (const line of readFileSync("wasm-std.json", "utf8").split("\n")) {
				if (!line.startsWith("{")) continue;
				for (const f of JSON.parse(line).filenames ?? [])
					if (f.endsWith(".rlib") && f.includes("/wasm32-unknown-unknown/"))
						copyFileSync(f, process.env.WASM_LIB + "/" + f.split("/").pop());
			}
		'
		for crate in core alloc std panic_abort compiler_builtins; do
			ls "$lib/lib$crate"-*.rlib
		done
		cd "opencode-$VER/packages/desktop"
		ln -sfnT "$(echo "$CARGO_HOME"/git/checkouts/rune-*/*)" rune
		bash "$PKGLUADIR/files/build-web.sh"
		test -s target/web/app_bg.wasm
	]],
		opts
	)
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
	-- The version, and the server gives out the web UI built here.
	cmd(
		[[
		"$ROOT/usr/bin/opencode" --version | grep -q "$VER"
		export HOME="$(mktemp -d)" OPENCODE_SERVER_PASSWORD=test
		unset XDG_CACHE_HOME XDG_CONFIG_HOME XDG_DATA_HOME XDG_STATE_HOME
		"$ROOT/usr/bin/opencode" serve --hostname 127.0.0.1 --port 41237 > serve.log 2>&1 &
		server=$!
		trap 'kill $server 2>/dev/null || true' EXIT
		if ! curl -fsS --retry 30 --retry-delay 1 --retry-all-errors -u opencode:test \
			-o served.wasm http://127.0.0.1:41237/app_bg.wasm; then
			cat serve.log
			exit 1
		fi
		cmp served.wasm "opencode-$VER/packages/desktop/target/web/app_bg.wasm"
	]],
		opts
	)
	return true
end
