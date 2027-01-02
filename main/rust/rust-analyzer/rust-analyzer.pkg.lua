local version = ZOI.VERSION or "2026-12-28"
local sha512 = "202d0a9a4641d0b0993dc0640344f94e2b00d47af19abc1b53c18023f7eece12bdc21a06ee9652378c05ab2e4c3adaef97df41458b428db79a076edcd753587b"
-- Upstream publishes no signature. The source is GitHub's archive of the
-- tag (upstream publishes no source tarball, only binaries), pinned by
-- hash. The version is upstream's tag,
-- verbatim.

metadata({
	name = "rust-analyzer",
	repo = "main/rust",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Rust compiler front-end for IDEs",
	website = "https://rust-analyzer.github.io/",
	git = "https://github.com/rust-lang/rust-analyzer",
	license = "MIT OR Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The rust-analyzer contributors",
		website = "https://github.com/rust-lang/rust-analyzer",
	},
	bins = { "rust-analyzer" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- A large Rust build, with LTO.
		tags = {
			["linux-amd64"] = "saas-linux-large-amd64",
			linux = "saas-linux-large-amd64",
		},
	},
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "rust-analyzer" },
		hints = { dnf = "rust-analyzer", pacman = "rust-analyzer" },
	},
	tags = { "rust", "lsp", "ide" },
	sources = {
		{
			url = "https://github.com/rust-lang/rust-analyzer/archive/refs/tags/" .. version .. ".tar.gz",
			name = "rust-analyzer-" .. version .. ".tar.gz",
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
					"zoi:@core/jemalloc",
					"zoi:@core/rust",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/jemalloc",
			"zoi:@core/rust:src",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = {
		VER = version,
		-- As Arch Linux: the system jemalloc, LTO and a version string.
		JEMALLOC_OVERRIDE = "/usr/lib/libjemalloc.so",
		CARGO_FEATURE_UNPREFIXED_MALLOC_ON_SUPPORTED_PLATFORMS = "1",
		CARGO_PROFILE_RELEASE_LTO = "true",
		CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "1",
		CFG_RELEASE = "1",
	},
}

function prepare()
	-- Crates are fetched into the build directory, so the offline build
	-- below finds them.
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "rust-analyzer-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "rust-analyzer-$VER"
		cargo build --release --locked --offline --features jemalloc
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "rust-analyzer-$VER"
		install -Dm755 target/release/rust-analyzer "$ROOT/usr/bin/rust-analyzer"
	]],
		opts
	)
	local src = "rust-analyzer-" .. version
	zlicense(src .. "/LICENSE-MIT")
	zlicense(src .. "/LICENSE-APACHE")
	zdoc(src .. "/README.md")
end

function test()
	-- The staged rust-analyzer parses Rust source into its syntax tree.
	cmd(
		[=[
		R="$ROOT/usr/bin/rust-analyzer"
		"$R" --version | grep -q 'rust-analyzer'
		printf 'fn zoi() -> u8 { 42 }\n' | "$R" parse > ra-test.txt
		grep -q '^SOURCE_FILE' ra-test.txt
		grep -q 'FN' ra-test.txt
		rm -f ra-test.txt
	]=],
		opts
	)
	return true
end
