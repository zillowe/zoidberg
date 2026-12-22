local version = ZOI.VERSION or "12.29.0"
local sha512 = "a7de66c7490e5c0e2e3e79cd2ed13e95d3eb1663c163f5e4cb621181d6d3529ef7c822ed75986329ab41f8260637067f53a9684d07f6b7ab401bc95544b0f6ce"
-- Upstream signs its release tags (Zoltan Kochan,
-- 7B74D1299568B586BA9962B5649E4D4AF74E7DEC, which Arch Linux checks) but
-- publishes no source tarball. This is GitHub's archive of the v12.29.0
-- tag, pinned by hash.

-- pnpm 12 is a Rust program. Its embedded JavaScript loader
-- (pnpm/crates/deps-restorer/src/cas-loader.mjs.inc) is generated with
-- esbuild and committed upstream; it is used as shipped (Arch Linux
-- regenerates it with npm), so building needs neither Node.js nor npm.
metadata({
	name = "pnpm",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Fast, disk space efficient package manager",
	website = "https://pnpm.io/",
	git = "https://github.com/pnpm/pnpm",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Zoltan Kochan and the pnpm contributors",
		website = "https://pnpm.io/",
	},
	bins = { "pnpm", "pnpx", "pn", "pnx" },
	scope = "system",
	-- Portable: the host provides glibc, sqlite and zstd (their compat
	-- tables), and in user or project scope it goes into the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	ci = {
		-- A release Rust build of a large workspace.
		tags = {
			["linux-amd64"] = "saas-linux-large-amd64",
			linux = "saas-linux-large-amd64",
		},
	},
	types = { "source" },
	quiet = { "build" },
	tags = { "rust", "javascript", "package-manager", "node" },
	sources = {
		{
			url = "https://github.com/pnpm/pnpm/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "pnpm-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
					"zoi:@core/sqlite",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/sqlite",
			"zoi:@core/zstd",
		},
		optional = {
			"zoi:@core/nodejs: run package scripts and JavaScript tools",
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
-- As Arch Linux: the system SQLite and zstd, found with pkg-config, instead
-- of the copies the crates bundle.
local opts = {
	check = true,
	env = {
		VER = version,
		LIBSQLITE3_SYS_USE_PKG_CONFIG = "1",
		ZSTD_SYS_USE_PKG_CONFIG = "1",
	},
}

function prepare()
	-- Crates are fetched into the build directory, so the offline build
	-- below finds them.
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "pnpm-$VER"
		test -s pnpm/crates/deps-restorer/src/cas-loader.mjs.inc
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	-- As Arch Linux (without its mold linker), then the completions the
	-- binary generates.
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "pnpm-$VER"
		cargo build --release --locked --offline --all-features -p pnpm-cli --bin pnpm
		mkdir -p gen
		target/release/pnpm completion bash > gen/pnpm
		target/release/pnpm completion fish > gen/pnpm.fish
		target/release/pnpm completion zsh > gen/_pnpm
	]],
		opts
	)
end

function package()
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	-- As Arch Linux: pnpx runs `pnpm dlx`, pn and pnx are the short names,
	-- and in system scope the profile scripts put pnpm's global commands
	-- ($PNPM_HOME/bin) on PATH.
	cmd(
		[[
		cd "pnpm-$VER"
		install -Dm755 target/release/pnpm "$DEST/usr/bin/pnpm"
		# The pnpm next to it: /usr/bin's, or the package store's.
		printf '#!/bin/sh\nexec "$(dirname "$0")/pnpm" dlx "$@"\n' > pnpx
		install -Dm755 pnpx "$DEST/usr/bin/pnpx"
		ln -s pnpm "$DEST/usr/bin/pn"
		ln -s pnpx "$DEST/usr/bin/pnx"
	]],
		opts
	)
	-- System scope only: the profile scripts putting pnpm's global commands
	-- on PATH.
	if ZOI.scope == "system" then
		cmd(
			[[
			install -Dm644 "$PKGLUADIR/files/pnpm.sh" "$ROOT/etc/profile.d/pnpm.sh"
			install -Dm644 "$PKGLUADIR/files/pnpm.fish" \
				"$ROOT/usr/share/fish/vendor_conf.d/pnpm.fish"
		]],
			opts
		)
	end

	local src = "pnpm-" .. version
	zshell(src .. "/gen/pnpm", "bash")
	zshell(src .. "/gen/pnpm.fish", "fish")
	zshell(src .. "/gen/_pnpm", "zsh")
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged pnpm reports its version, and the completions its build
	-- generated are there.
	cmd(
		[=[
		"$ROOT/usr/bin/pnpm" --version | grep -qF "$VER"
		for f in pnpm _pnpm pnpm.fish; do
			test -s "pnpm-$VER/gen/$f"
		done
	]=],
		opts
	)
	return true
end
