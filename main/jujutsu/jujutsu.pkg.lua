local version = ZOI.VERSION or "0.48.0"
local sha512 = "4fac9fc1428f5418b4eafed8fc1ab49604514fe738dfcc3d99860e0ea181db4725988798d2865c965fd45d83674f2d9234a94049eb76e9a3b5e5d7c4534a4c5a"
-- Upstream publishes no signature or source tarball (its jj-cli crate
-- holds only the command's crate, not the workspace with its tests and
-- documentation). This is GitHub's archive of the v0.48.0 tag, pinned by
-- the sha512 Alpine Linux's APKBUILD publishes; its sha256 matches Arch
-- Linux's PKGBUILD.

-- Jujutsu (jj), built as Arch Linux builds it: the jj-cli crate with all
-- features (git, watchman), Arch's release profile (thin LTO, one codegen
-- unit, debug information kept for the debug sub-package), completions for
-- bash, zsh and elvish, the man pages jj generates and the documentation.
-- The fish completion is left out as Arch does (fish ships its own jj
-- completion, which asks jj; Arch issue jujutsu#2). Upstream's tests run in
-- test(), as Arch's check(), with the same three skipped. The crates are
-- fetched (pinned by Cargo.lock) in prepare(), so the build is offline.

metadata({
	name = "jujutsu",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Git-compatible version control system that is both simple and powerful",
	website = "https://jj-vcs.github.io/jj/",
	git = "https://github.com/jj-vcs/jj",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Martin von Zweigbergk and the Jujutsu contributors",
		website = "https://github.com/jj-vcs/jj",
	},
	bins = { "jj" },
	scope = "system",
	-- Portable: the host provides glibc and the like (their compat tables),
	-- and in user or project scope it goes into the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		commands = { "jj" },
		hints = { dnf = "jujutsu", pacman = "jujutsu", apt = "jujutsu" },
	},
	tags = { "rust", "cli", "vcs", "git" },
	sources = {
		{
			url = "https://github.com/jj-vcs/jj/archive/v" .. version .. ".tar.gz",
			name = "jujutsu-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
	ci = { tags = { ["linux-amd64"] = "saas-linux-2xlarge-amd64", linux = "saas-linux-2xlarge-amd64" }, timeout = "5h" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- Builds the vendored zlib-ng of the gix crates, as Arch.
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/git",
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
		},
		optional = {
			"zoi:@core/git: fetching and pushing through git (git.subprocess, the default)",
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
-- Arch Linux's release profile.
local opts = {
	check = true,
	env = {
		VER = version,
		CARGO_PROFILE_RELEASE_DEBUG = "2",
		CARGO_PROFILE_RELEASE_STRIP = "false",
		CARGO_PROFILE_RELEASE_LTO = "thin",
		CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "1",
		CARGO_PROFILE_RELEASE_OPT_LEVEL = "3",
	},
}

local src = "jj-" .. version

function prepare()
	-- Crates are fetched into the build directory, so the offline build
	-- below finds them.
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "jj-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		export CFLAGS="${CFLAGS:-} -ffat-lto-objects"
		cd "jj-$VER"
		cargo build --frozen --release --all-features --package jj-cli
		jj=target/release/jj
		mkdir -p completions manpages
		"$jj" util completion bash > completions/jj
		"$jj" util completion zsh > completions/_jj
		"$jj" util completion elvish > completions/jj.elv
		"$jj" util install-man-pages manpages
	]],
		opts
	)
end

function package()
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	cmd(
		[[
		cd "jj-$VER"
		install -Dm755 target/release/jj "$DEST/usr/bin/jj"
		install -Dm644 -t "$DEST/usr/share/doc/jujutsu" ./*.md
		cp -r docs "$DEST/usr/share/doc/jujutsu/docs"
		# A link into the source tree, dead once installed (as Arch).
		rm -f "$DEST/usr/share/doc/jujutsu/docs/cli-reference.md"
	]],
		opts
	)

	zshell(src .. "/completions/jj", "bash")
	zshell(src .. "/completions/_jj", "zsh")
	zshell(src .. "/completions/jj.elv", "elvish")
	zman(src .. "/manpages/man1")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (Arch Linux's check(), skipping the three Arch skips:
	-- they depend on an external diff tool's configuration, a terminal, or
	-- an editor), then the staged jj: a repository with a described commit.
	cmd(
		[=[
		export CARGO_HOME="$PWD/cargo-home"
		export CFLAGS="${CFLAGS:-} -ffat-lto-objects"
		(
			cd "jj-$VER"
			cargo test --frozen --all-features --package jj-cli -- \
				--skip test_diff_command \
				--skip test_acls::test_diff \
				--skip test_converge_command::test_converge_description_changed_inconsistently::dont_invoke_text_editor
		)

		export HOME="$(mktemp -d "$PWD/jj-home.XXXXXX")" XDG_CONFIG_HOME=
		export JJ_USER=zoi JJ_EMAIL=zoi@example.invalid
		J="$ROOT/usr/bin/jj"
		"$J" --version | grep -qF "jj $VER"
		test -s "$ROOT/usr/share/man/man1/jj.1"
		"$J" git init "$HOME/repo"
		cd "$HOME/repo"
		printf 'zoidberg\n' > file.txt
		"$J" describe -m 'zoi test'
		"$J" log --no-graph -r @ -T description | grep -qx 'zoi test'
		"$J" file list | grep -qx file.txt
		cd /
		rm -rf "$HOME"
	]=],
		opts
	)
	return true
end
