local version = ZOI.VERSION or "1.59.0"
-- The crate from crates.io (Arch Linux builds GitHub's archive of the
-- tag). The hash matches Gentoo's Manifest, and its sha256 the crates.io
-- index.
local sha512 = "2994888fd21f12f90cebb0a97be873cc9cb200ff1ce619997dbf711c04ebe930d18e1ba88a4c559943ce38013dbb579a6b5e295d244a6d0b975daf6b4787c6be"

metadata({
	name = "just",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A handy way to save and run project-specific commands",
	website = "https://just.systems",
	git = "https://github.com/casey/just",
	license = "CC0-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Casey Rodarmor",
		website = "https://github.com/casey/just",
	},
	bins = { "just" },
	scope = "system",
	-- Portable: it needs only glibc and libgcc, which every host provides
	-- (their compat tables). In user or project scope it goes into the
	-- package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	tags = { "rust", "cli", "build-tool", "task-runner" },
	sources = {
		{
			url = "https://static.crates.io/crates/just/just-" .. version .. ".crate",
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
local opts = {
	check = true,
	env = { VER = version },
}

function prepare()
	cmd(
		[[
		tar -xf "just-$VER.crate"
		export CARGO_HOME="$PWD/cargo-home"
		cd "just-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	-- As Arch Linux: an optimized LTO build, and the man page just writes.
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		export CARGO_PROFILE_RELEASE_LTO=true CARGO_PROFILE_RELEASE_CODEGEN_UNITS=1
		export CARGO_PROFILE_RELEASE_OPT_LEVEL=3
		cd "just-$VER"
		cargo build --frozen --release
		mkdir -p man
		target/release/just --man > man/just.1
	]],
		opts
	)
end

function package()
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	cmd(
		[[
		cd "just-$VER"
		install -D -m755 target/release/just "$DEST/usr/bin/just"
		mkdir -p gen
		cp completions/just.bash gen/just
		cp completions/just.zsh gen/_just
		cp completions/just.fish gen/just.fish
		cp completions/just.elvish gen/just.elv
	]],
		opts
	)
	-- The man page and completions go where each scope's man and shells
	-- look, under the names the shells load them by.
	local src = "just-" .. version
	zman(src .. "/man/just.1")
	zshell(src .. "/gen/just", "bash")
	zshell(src .. "/gen/_just", "zsh")
	zshell(src .. "/gen/just.fish", "fish")
	zshell(src .. "/gen/just.elv", "elvish")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Arch Linux's check only type-checks the crate; here the staged just
	-- runs a justfile: recipe dependencies, variables, arguments, a
	-- failing recipe, and listing.
	cmd(
		[[
		j="$ROOT/usr/bin/just"
		"$j" --version | grep -qF "just $VER"
		w="$(mktemp -d "$PWD/just-test.XXXXXX")"
		cd "$w"
		cat > justfile <<'JUST'
name := "zoi"

greet who=name: setup
	@echo "hello {{who}}"

setup:
	@echo setup

fail:
	@exit 3
JUST
		test "$("$j" greet)" = "$(printf 'setup\nhello zoi')"
		test "$("$j" greet world)" = "$(printf 'setup\nhello world')"
		if "$j" fail 2>/dev/null; then exit 1; fi
		"$j" --list | grep -q 'greet who=.*'
		cd - >/dev/null
		rm -rf "$w"
	]],
		opts
	)
	return true
end
