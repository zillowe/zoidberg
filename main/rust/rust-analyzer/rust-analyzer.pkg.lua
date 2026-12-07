local version = ZOI.VERSION or "2026-12-07"
local sha512 = "0c8e63444842f8410f4a48ebedba8a739ba59e887f5118b8b59d0051e85e09359b0dd8faf5fb9f9ddcc894e178f6866e81b8aa79747ac1128a33be686b0f8567"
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
		SHA512 = sha512,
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
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/rust-lang/rust-analyzer/archive/refs/tags/$VER.tar.gz" \
			-o "rust-analyzer-$VER.tar.gz"
		echo "$SHA512  rust-analyzer-$VER.tar.gz" | sha512sum -c -
		tar -xf "rust-analyzer-$VER.tar.gz"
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
	cmd([["$ROOT/usr/bin/rust-analyzer" --version]], opts)
	return true
end
