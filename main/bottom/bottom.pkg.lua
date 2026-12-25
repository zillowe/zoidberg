local version = ZOI.VERSION or "0.15.0"
local sha512 = "23bdc185143936f01249d1e77639b75ea1915c3c2c27e304f37ebedc432f5de5d8e42c1fea018b41c4083a9216df335d0f2e6d2749998ba1ad8e82f0e23f0967"
-- Upstream publishes no signature. Arch Linux clones the 0.15.0 tag; this
-- is GitHub's archive of it, pinned by hash. Its files are identical to the
-- tag's, whose `git archive` matches Arch Linux's sha512.

metadata({
	name = "bottom",
	repo = "main",
	version = version,
	revision = "2",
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
	-- Portable: the host provides glibc and the like (their compat tables),
	-- and in user or project scope it goes into the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	tags = { "rust", "cli", "tui", "monitor" },
	sources = {
		{
			url = "https://github.com/ClementTsang/bottom/archive/refs/tags/" .. version .. ".tar.gz",
			name = "bottom-" .. version .. ".tar.gz",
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
-- As Arch Linux: debug information (split off into the debug sub-package)
-- and thin LTO.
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

function prepare()
	-- Crates are fetched into the build directory (CARGO_HOME, as Arch
	-- Linux sets it), so the offline build below finds them.
	cmd(
		[[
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
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	-- Documentation as Arch Linux ships it; the bash completion is installed
	-- as `btm`, the name bash-completion loads it by.
	cmd(
		[[
		cd "bottom-$VER"
		install -Dm755 target/release/btm "$DEST/usr/bin/btm"
		doc="$DEST/usr/share/doc/bottom"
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
	-- bottom is interactive; the staged btm reports its version, and the man
	-- page and bash completion its build generated are there.
	cmd(
		[=[
		"$ROOT/usr/bin/btm" --version | grep -qF "bottom $VER"
		test -s "bottom-$VER/target/tmp/bottom/manpage/btm.1"
		test -s "bottom-$VER/gen/btm"
	]=],
		opts
	)
	return true
end
