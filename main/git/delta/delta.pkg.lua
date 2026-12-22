local version = ZOI.VERSION or "0.25.0"
local sha256 = "061c0d3dc26df60a0b3ec2fb6d785cd7e2bdb3dba53199989cb948789963749e"
-- Upstream publishes no signature or release tarball (Arch Linux clones the
-- tag). The source is the git-delta crate on crates.io (upstream's own
-- `cargo publish` of the tag, with its Cargo.lock), pinned by the sha256
-- crates.io's index publishes for it.

-- delta (Arch Linux's git-delta), built as Arch Linux builds it: with
-- --all-features (the `delta tui` git client and `delta rgi`), linked to the
-- system libgit2, oniguruma and SQLite instead of vendored copies, with
-- completions for bash, elvish, fish and zsh, the themes file and the
-- README. Arch also runs upstream's tests; they are run in test(). The
-- crates are fetched (pinned by Cargo.lock) in prepare(), so the build is
-- offline.

metadata({
	name = "delta",
	repo = "main/git",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Syntax-highlighting pager for git, diff and grep output",
	website = "https://dandavison.github.io/delta/",
	git = "https://github.com/dandavison/delta",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dan Davison and the delta contributors",
		website = "https://github.com/dandavison/delta",
	},
	bins = { "delta" },
	scope = "system",
	-- Portable: the host provides glibc and the like (their compat tables);
	-- libgit2, oniguruma and SQLite, which hosts often have under other
	-- library names, are installed privately where they are missing, and
	-- delta finds them through its RUNPATH. In user or project scope it goes
	-- into the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		commands = { "delta" },
		hints = { dnf = "git-delta", pacman = "git-delta", apt = "git-delta" },
	},
	tags = { "rust", "cli", "git", "diff", "pager", "syntax-highlighting" },
	sources = {
		{
			url = "https://static.crates.io/crates/git-delta/git-delta-" .. version .. ".crate",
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
					"zoi:@core/git",
					"zoi:@core/libgit2",
					"zoi:@core/oniguruma",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
					"zoi:@core/sqlite",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/libgit2",
			"zoi:@core/oniguruma",
			"zoi:@core/sqlite",
		},
		optional = {
			"zoi:@core/git: the pager git runs for diffs",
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

-- Where delta finds libraries Zoi installed privately, relative to it (Zoi
-- before 1.31 does not define ZOI.PRIVATE_RPATH).
local private_rpath = ZOI.PRIVATE_RPATH or "$ORIGIN/../lib/zoi-private"

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
-- As Arch Linux: the system oniguruma, SQLite and libgit2 (no fallback to
-- the vendored copy), and its release profile (fat LTO, one codegen unit,
-- upstream issue 2122; debug information kept for the debug sub-package).
local opts = {
	check = true,
	env = {
		VER = version,
		PRIVATE_RPATH = private_rpath,
		RUSTONIG_DYNAMIC_LIBONIG = "1",
		LIBSQLITE3_SYS_USE_PKG_CONFIG = "1",
		LIBGIT2_NO_VENDOR = "1",
		CARGO_PROFILE_RELEASE_LTO = "true",
		CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "1",
		CARGO_PROFILE_RELEASE_DEBUG = "2",
	},
}

function prepare()
	-- Crates are fetched into the build directory, so the offline build
	-- below finds them.
	cmd(
		[[
		tar -xf "git-delta-$VER.crate"
		export CARGO_HOME="$PWD/cargo-home"
		cd "git-delta-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		# Cargo hands the flag to the linker without a shell, so the
		# $ORIGIN in it arrives intact.
		export RUSTFLAGS="${RUSTFLAGS:-} -C link-arg=-Wl,-rpath,$PRIVATE_RPATH"
		cd "git-delta-$VER"
		cargo build --frozen --release --all-features
		# Under the names the shells load them by (zshell links them as
		# they are named).
		mkdir -p completions
		target/release/delta --generate-completion=bash > completions/delta
		target/release/delta --generate-completion=zsh > completions/_delta
		target/release/delta --generate-completion=fish > completions/delta.fish
		target/release/delta --generate-completion=elvish > completions/delta.elv
	]],
		opts
	)
end

function package()
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	cmd(
		[[
		cd "git-delta-$VER"
		install -Dm755 target/release/delta "$DEST/usr/bin/delta"
		install -Dm644 themes.gitconfig "$DEST/usr/share/git-delta/themes.gitconfig"
		install -Dm644 README.md "$DEST/usr/share/doc/git-delta/README.md"
	]],
		opts
	)

	local src = "git-delta-" .. version
	zshell(src .. "/completions/delta", "bash")
	zshell(src .. "/completions/_delta", "zsh")
	zshell(src .. "/completions/delta.fish", "fish")
	zshell(src .. "/completions/delta.elv", "elvish")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (as Arch's check()), then the staged delta: the
	-- version, a diff of two files rendered with the changed line, and the
	-- links to the system libgit2 and oniguruma.
	cmd(
		[=[
		export CARGO_HOME="$PWD/cargo-home"
		export RUSTFLAGS="${RUSTFLAGS:-} -C link-arg=-Wl,-rpath,$PRIVATE_RPATH"
		(cd "git-delta-$VER" && cargo test --frozen --all-features)

		export HOME="$(mktemp -d "$PWD/delta-home.XXXXXX")"
		D="$ROOT/usr/bin/delta"
		"$D" --version | grep -qF "delta $VER"
		printf 'zoi\n' > "$HOME/a"
		printf 'zoidberg\n' > "$HOME/b"
		"$D" --no-gitconfig --paging=never "$HOME/a" "$HOME/b" | grep -q zoidberg
		for lib in libgit2 libonig; do
			readelf -d "$D" | grep -q "$lib"
		done
		rm -rf "$HOME"
	]=],
		opts
	)
	return true
end
