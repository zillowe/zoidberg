local version = ZOI.VERSION or "0.23.5"
local sha512 = "6a9b26ee9b000bb8fb9e4e7e7d984e20295b6a4eb85e6d4d6327efcf4fdffbea7fa4e40c485ec4a51f4f49231d11c82059dfaad1637971c10c8369347c9de4f5"
-- Upstream publishes no signature; this is GitHub's archive of the v0.23.5
-- tag, as Arch Linux uses it, pinned by hash. The hash matches Gentoo's
-- Manifest (sha512) and Arch Linux's PKGBUILD (sha256 and b2).

metadata({
	name = "eza",
	repo = "main",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "A modern replacement for ls (community fork of exa)",
	website = "https://eza.rocks",
	git = "https://github.com/eza-community/eza",
	license = "EUPL-1.2",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The eza contributors",
		website = "https://github.com/eza-community/eza",
	},
	-- With the exa compatibility link Arch Linux ships.
	bins = { "eza", "exa" },
	provides = { "exa" },
	scope = "system",
	-- Portable: the host provides glibc and the like (their compat tables);
	-- libgit2, which hosts often have under another library name, is
	-- installed privately where it is missing, and eza finds it through its
	-- RUNPATH. In user or project scope it goes into the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	tags = { "rust", "cli", "ls" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/libgit2",
					"zoi:@core/lowdown",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/libgit2",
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

-- Where eza finds libraries Zoi installed privately, relative to it (Zoi
-- before 1.31 does not define ZOI.PRIVATE_RPATH).
local private_rpath = ZOI.PRIVATE_RPATH or "$ORIGIN/../lib/zoi-private"

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
-- As Arch Linux: debug information (split off into the debug sub-package),
-- LTO, and the system libgit2 (the build fails if it is out of range
-- rather than building the copy bundled in libgit2-sys).
local opts = {
	check = true,
	env = {
		DEST = stage_root(),
		VER = version,
		SHA512 = sha512,
		PRIVATE_RPATH = private_rpath,
		CARGO_PROFILE_RELEASE_DEBUG = "2",
		CARGO_PROFILE_RELEASE_STRIP = "false",
		CARGO_PROFILE_RELEASE_LTO = "true",
		CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "1",
		CARGO_PROFILE_RELEASE_OPT_LEVEL = "3",
		LIBGIT2_NO_VENDOR = "1",
	},
}

function prepare()
	-- Crates are fetched into the build directory (CARGO_HOME, as Arch
	-- Linux sets it), so the offline build below finds them.
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/eza-community/eza/archive/refs/tags/v$VER/eza-$VER.tar.gz" \
			-o "eza-$VER.tar.gz"
		echo "$SHA512  eza-$VER.tar.gz" | sha512sum -c -
		tar -xf "eza-$VER.tar.gz"
		export CARGO_HOME="$PWD/cargo-home"
		cd "eza-$VER"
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
		# Cargo hands the flag to the linker without a shell, so the
		# $ORIGIN in it arrives intact.
		export RUSTFLAGS="${RUSTFLAGS:-} -C link-arg=-Wl,-rpath,$PRIVATE_RPATH"
		cd "eza-$VER"
		cargo build --frozen --release
		# The man pages, as upstream's justfile makes them (version filled in),
		# with lowdown instead of pandoc (Arch Linux): it reads the same
		# Pandoc-style title line.
		mkdir -p target/man
		for manpage in eza.1 eza_colors.5 eza_colors-explanation.5; do
			sed "s/\$version/v$VER/g" "man/$manpage.md" |
				lowdown -s -Tman -o "target/man/$manpage"
		done
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "eza-$VER"
		install -Dm755 target/release/eza "$DEST/usr/bin/eza"
		ln -s eza "$DEST/usr/bin/exa"
	]],
		opts
	)

	local src = "eza-" .. version
	zshell(src .. "/completions/bash/eza", "bash")
	zshell(src .. "/completions/zsh/_eza", "zsh")
	zshell(src .. "/completions/fish/eza.fish", "fish")
	zman(src .. "/target/man/eza.1")
	zman(src .. "/target/man/eza_colors.5")
	zman(src .. "/target/man/eza_colors-explanation.5")
	zlicense(src .. "/LICENSE.txt")
end

function test()
	cmd([["$ROOT/usr/bin/eza" --version]], opts)
	return true
end
