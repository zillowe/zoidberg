local version = ZOI.VERSION or "2.14.2"
-- Upstream publishes no signature. GitHub's archive of the v<version> tag,
-- as Arch Linux builds it; the hash is Arch's (sha512sums).
local sha512 =
	"e7d9995794bb62703a95c28a12669a6912a97bf007961558df64b52d3110fd027b72ebd79352b3d1ceb12b800d9202b35f44e06b1e46038d2244cfd3d69490eb"

metadata({
	name = "git-cliff",
	repo = "main",
	version = version,
	revision = "3",
	description = "A highly customizable changelog generator",
	git = "https://github.com/orhun/git-cliff",
	website = "https://git-cliff.org",
	license = "MIT OR Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Orhun Parmaksız",
		website = "https://orhun.dev",
	},
	bins = { "git-cliff" },
	replaces = { "@extra/git-cliff<=2.14.2" },
	types = { "source" },
	platforms = { "linux-amd64" },
	tags = { "rust", "git", "cli", "changelog" },
	sources = {
		{
			url = "https://github.com/orhun/git-cliff/archive/v" .. version .. ".tar.gz",
			name = "git-cliff-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/rust",
					"zoi:@core/pkgconf",
					"zoi:@core/libgit2",
					"zoi:@core/zlib",
					"zoi:@core/git",
				},
			},
		},
	},
	-- As Arch Linux: the system libgit2 (LIBGIT2_NO_VENDOR) and zlib.
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/libgit2",
			"zoi:@core/zlib",
		},
	},
})

-- Every shell step runs checked, with the crates in the build directory.
local opts = { check = true, env = { VER = version, LIBGIT2_NO_VENDOR = "1" } }
local src = "git-cliff-" .. version

function prepare()
	-- The crates Cargo.lock names, so the build runs offline.
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "git-cliff-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	-- As Arch Linux: the system libgit2, the forge integrations, and the
	-- completions and man page its helper programs generate.
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "git-cliff-$VER"
		cargo build --release --frozen --no-default-features \
			--features github --features gitlab --features bitbucket --features gitea
		# Not in prepare(): the source bundle drops empty directories.
		mkdir -p completions man
		OUT_DIR=completions/ ./target/release/git-cliff-completions
		OUT_DIR=man/ ./target/release/git-cliff-mangen
	]],
		opts
	)
end

function package()
	zcp(src .. "/target/release/git-cliff", "${pkgstore}/bin/git-cliff")

	zdoc(src .. "/README.md")
	zlicense(src .. "/LICENSE-MIT")
	zlicense(src .. "/LICENSE-APACHE")

	zshell(src .. "/completions/git-cliff.bash", "bash")
	zshell(src .. "/completions/git-cliff.fish", "fish")
	zshell(src .. "/completions/_git-cliff", "zsh")

	zman(src .. "/man/git-cliff.1")
end

function uninstall() end

function test()
	-- Upstream's tests, as Arch Linux's check() runs them (without the ones
	-- that need git-cliff's own repository); then the staged git-cliff
	-- writes a changelog for a repository of the test's own, with its
	-- default configuration.
	cmd(
		[[
		(
			export CARGO_HOME="$PWD/cargo-home"
			cd "git-cliff-$VER"
			cargo test --frozen -- --skip "repo::test"
		)
		C="$BIN/git-cliff"
		"$C" --version | grep -qF "$VER"
		w="$(mktemp -d "$PWD/cliff-test.XXXXXX")"
		export GIT_AUTHOR_NAME=Zoi GIT_AUTHOR_EMAIL=zoi@test.invalid
		export GIT_COMMITTER_NAME=Zoi GIT_COMMITTER_EMAIL=zoi@test.invalid
		git -C "$w" init -q
		git -C "$w" commit -q --allow-empty -m 'feat: add the zoidberg command'
		git -C "$w" tag v0.1.0
		(cd "$w" && "$C" --tag v0.1.0) | grep -q 'add the zoidberg command'
		rm -rf "$w"
	]],
		{ check = true, env = { BIN = LOCATION.PKGSTORE .. "/bin", VER = version, LIBGIT2_NO_VENDOR = "1" } }
	)
	return true
end
