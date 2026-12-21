local version = ZOI.VERSION or "0.11.0"
local sha512 = "a9039d91cd0e4dbe6ed0f238e076c9d22db4e40fab6564b53ca98ad45b2d6e551a4d779cdbd5a00fe915e66084b39a39db6b5ae52b7679945011731433a86e57"
-- Upstream publishes no signature. Arch Linux clones the v0.11.0 tag; this
-- is GitHub's archive of it, pinned by hash. The hash matches Gentoo's
-- Manifest (sha512).

metadata({
	name = "zoxide",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A smarter cd command for your terminal",
	website = "https://github.com/ajeetdsouza/zoxide",
	git = "https://github.com/ajeetdsouza/zoxide",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ajeet D'Souza",
		website = "https://github.com/ajeetdsouza",
	},
	bins = { "zoxide" },
	scope = "system",
	-- Portable: the host provides glibc and the like (their compat tables),
	-- and in user or project scope it goes into the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	tags = { "rust", "cli", "shell", "cd" },
	sources = {
		{
			url = "https://github.com/ajeetdsouza/zoxide/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "zoxide-" .. version .. ".tar.gz",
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
			"zoi:@main/fzf: for interactive selection",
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
		cd "zoxide-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD.
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "zoxide-$VER"
		cargo build --frozen --release --all-features
	]],
		opts
	)
end

function package()
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	-- The bash completion is installed as `zoxide`, the name bash-completion
	-- loads it by; the Nushell one goes where Arch Linux puts it (zshell()
	-- has no Nushell target).
	cmd(
		[[
		cd "zoxide-$VER"
		install -Dm755 target/release/zoxide "$DEST/usr/bin/zoxide"
		install -Dm644 contrib/completions/zoxide.bash gen/zoxide
		install -Dm644 contrib/completions/zoxide.nu \
			"$DEST/usr/share/nushell/vendor/autoload/zoxide.nu"
	]],
		opts
	)

	local src = "zoxide-" .. version
	zshell(src .. "/gen/zoxide", "bash")
	zshell(src .. "/contrib/completions/_zoxide", "zsh")
	zshell(src .. "/contrib/completions/zoxide.fish", "fish")
	zman(src .. "/man/man1")
	zdoc(src .. "/README.md")
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged zoxide, with a database of its own, remembers a directory and
	-- finds it again from part of its name; its shell init is generated.
	cmd(
		[=[
		Z="$ROOT/usr/bin/zoxide"
		"$Z" --version | grep -qF "zoxide $VER"
		w="$(mktemp -d "$PWD/zoxide-test.XXXXXX")"
		export _ZO_DATA_DIR="$w/data"
		mkdir -p "$w/data" "$w/projects/zoidberg"
		"$Z" add "$w/projects/zoidberg"
		test "$("$Z" query zoid)" = "$w/projects/zoidberg"
		"$Z" init bash | grep -q __zoxide
		rm -rf "$w"
	]=],
		opts
	)
	return true
end
