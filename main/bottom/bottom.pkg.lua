local version = ZOI.VERSION or "0.15.0"
local sha512 = "23bdc185143936f01249d1e77639b75ea1915c3c2c27e304f37ebedc432f5de5d8e42c1fea018b41c4083a9216df335d0f2e6d2749998ba1ad8e82f0e23f0967"
-- Upstream publishes no signature. Arch Linux clones the 0.15.0 tag; this
-- is GitHub's archive of it, pinned by hash. Its files are identical to the
-- tag's, whose `git archive` matches Arch Linux's sha512.

metadata({
	name = "bottom",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A graphical process/system monitor",
	website = "https://bottom.pages.dev/",
	git = "https://github.com/ClementTsang/bottom",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Clement Tsang",
		website = "https://github.com/ClementTsang",
	},
	bins = { "btm" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "btm" },
		hints = { pacman = "bottom" },
	},
	tags = { "rust", "cli", "tui", "monitor" },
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
-- As Arch Linux: debug information (split off into the debug sub-package)
-- and thin LTO.
local opts = {
	check = true,
	env = {
		VER = version,
		SHA512 = sha512,
		CARGO_PROFILE_RELEASE_DEBUG = "2",
		CARGO_PROFILE_RELEASE_STRIP = "false",
		CARGO_PROFILE_RELEASE_LTO = "thin",
		CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "1",
		CARGO_PROFILE_RELEASE_OPT_LEVEL = "3",
	},
}

function prepare()
	-- Crates are fetched into the build directory (CARGO_HOME, as Arch
	-- Linux sets it), so the offline build below finds them.
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/ClementTsang/bottom/archive/refs/tags/$VER.tar.gz" \
			-o "bottom-$VER.tar.gz"
		echo "$SHA512  bottom-$VER.tar.gz" | sha512sum -c -
		tar -xf "bottom-$VER.tar.gz"
		export CARGO_HOME="$PWD/cargo-home"
		cd "bottom-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	-- As Arch Linux: the release features (battery, NVIDIA GPU via NVML,
	-- loaded at runtime, and ZFS), and BTM_GENERATE, with which the build
	-- script writes the man page and completions into target/tmp/bottom.
	-- --frozen as the other Rust recipes (Arch uses --locked here; the
	-- crates were all fetched above).
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		export BTM_GENERATE=true
		cd "bottom-$VER"
		cargo build --frozen --release --features deploy
	]],
		opts
	)
end

function package()
	-- Documentation as Arch Linux ships it; the bash completion is installed
	-- as `btm`, the name bash-completion loads it by.
	cmd(
		[[
		cd "bottom-$VER"
		install -Dm755 target/release/btm "$ROOT/usr/bin/btm"
		doc="$ROOT/usr/share/doc/bottom"
		install -Dm644 -t "$doc" ./*.md
		cp -r docs sample_configs "$doc"
		rm -f "$doc/docs/.gitignore"
		install -Dm644 target/tmp/bottom/completion/btm.bash gen/btm
	]],
		opts
	)

	local src = "bottom-" .. version
	local gen = src .. "/target/tmp/bottom"
	zman(gen .. "/manpage/btm.1")
	zshell(src .. "/gen/btm", "bash")
	zshell(gen .. "/completion/_btm", "zsh")
	zshell(gen .. "/completion/btm.fish", "fish")
	zlicense(src .. "/LICENSE")
end

function test()
	cmd([["$ROOT/usr/bin/btm" --version]], opts)
	return true
end
