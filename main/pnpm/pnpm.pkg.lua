local version = ZOI.VERSION or "12.26.0"
local sha512 = "af4ce1eaf0302c9d8867e8a373d5258acf64a31d639bb4df8b6b460fa4dc4ee8cba9ed8637fec237af33f831c91c273bf8a9b0d2f70f73a5cdd6e809c2ec18f5"
-- Upstream signs its release tags (Zoltan Kochan,
-- 7B74D1299568B586BA9962B5649E4D4AF74E7DEC, which Arch Linux checks) but
-- publishes no source tarball. This is GitHub's archive of the v12.26.0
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
	scopes = { "system" },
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
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "pnpm" },
		hints = { dnf = "pnpm", pacman = "pnpm" },
	},
	tags = { "rust", "javascript", "package-manager", "node" },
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
-- As Arch Linux: the system SQLite and zstd, found with pkg-config, instead
-- of the copies the crates bundle.
local opts = {
	check = true,
	env = {
		VER = version,
		SHA512 = sha512,
		LIBSQLITE3_SYS_USE_PKG_CONFIG = "1",
		ZSTD_SYS_USE_PKG_CONFIG = "1",
	},
}

function prepare()
	-- Crates are fetched into the build directory, so the offline build
	-- below finds them.
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/pnpm/pnpm/archive/refs/tags/v$VER.tar.gz" \
			-o "pnpm-$VER.tar.gz"
		echo "$SHA512  pnpm-$VER.tar.gz" | sha512sum -c -
		tar -xf "pnpm-$VER.tar.gz"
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
	-- As Arch Linux: pnpx runs `pnpm dlx`, pn and pnx are the short names,
	-- and the profile scripts put pnpm's global commands ($PNPM_HOME/bin)
	-- on PATH.
	cmd(
		[[
		cd "pnpm-$VER"
		install -Dm755 target/release/pnpm "$ROOT/usr/bin/pnpm"
		printf '#!/bin/sh\nexec /usr/bin/pnpm dlx "$@"\n' > pnpx
		install -Dm755 pnpx "$ROOT/usr/bin/pnpx"
		ln -s pnpm "$ROOT/usr/bin/pn"
		ln -s pnpx "$ROOT/usr/bin/pnx"
		install -Dm644 "$PKGLUADIR/files/pnpm.sh" "$ROOT/etc/profile.d/pnpm.sh"
		install -Dm644 "$PKGLUADIR/files/pnpm.fish" \
			"$ROOT/usr/share/fish/vendor_conf.d/pnpm.fish"
	]],
		opts
	)

	local src = "pnpm-" .. version
	zshell(src .. "/gen/pnpm", "bash")
	zshell(src .. "/gen/pnpm.fish", "fish")
	zshell(src .. "/gen/_pnpm", "zsh")
	zlicense(src .. "/LICENSE")
end

function test()
	cmd([["$ROOT/usr/bin/pnpm" --version]], opts)
	return true
end
