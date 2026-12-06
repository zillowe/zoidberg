local version = ZOI.VERSION or "1.59.0"
-- The crate from crates.io (Arch Linux builds GitHub's archive of the
-- tag). The hash matches Gentoo's Manifest, and its sha256 the crates.io
-- index.
local sha512 = "2994888fd21f12f90cebb0a97be873cc9cb200ff1ce619997dbf711c04ebe930d18e1ba88a4c559943ce38013dbb579a6b5e295d244a6d0b975daf6b4787c6be"

metadata({
	name = "just",
	repo = "core",
	version = version,
	revision = "1",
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
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "just" },
		hints = { dnf = "just", pacman = "just" },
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://static.crates.io/crates/just/just-$VER.crate" -o "just-$VER.crate"
		echo "$SHA512  just-$VER.crate" | sha512sum -c -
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
	cmd(
		[[
		cd "just-$VER"
		install -D -m755 target/release/just "$ROOT/usr/bin/just"
		install -D -m644 man/just.1 "$ROOT/usr/share/man/man1/just.1"
		install -D -m644 completions/just.bash "$ROOT/usr/share/bash-completion/completions/just"
		install -D -m644 completions/just.zsh "$ROOT/usr/share/zsh/site-functions/_just"
		install -D -m644 completions/just.fish "$ROOT/usr/share/fish/vendor_completions.d/just.fish"
		install -D -m644 completions/just.elvish "$ROOT/usr/share/elvish/lib/just.elv"
	]],
		opts
	)
	local src = "just-" .. version
	zlicense(src .. "/LICENSE")
end

function test()
	cmd([["$ROOT/usr/bin/just" --version | grep -F "$VER"]], opts)
	return true
end
