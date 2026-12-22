local version = ZOI.VERSION or "3.27.0"
-- Upstream publishes no signature, and no distribution pins an archive of
-- this release (Arch Linux builds the git tag). The tag is cloned and must
-- point at the commit it named when this version was packaged (v3.27.0 is
-- a lightweight tag).
local commit = "adf0297c2e68709fa837a09a187e411ced06e49e"

metadata({
	name = "bacon",
	repo = "extra",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A background rust code checker",
	website = "https://dystroy.org/bacon",
	git = "https://github.com/Canop/bacon",
	license = "AGPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Denys Séguret",
		website = "https://dystroy.org",
	},
	bins = { "bacon" },
	types = { "source" },
	platforms = { "linux-amd64" },
	tags = { "rust", "code-checker", "cli" },
})

dependencies({
	build = {
		types = {
			source = {
				required = { "zoi:@core/rust", "zoi:@core/git" },
			},
		},
	},
	runtime = {
		optional = {
			"native:cargo: for use with Rust",
			"native:clang: for use with C++ via clang",
			"native:gcc: for use with C++ via gcc",
			"native:eslint: for use with JavaScript",
			"native:python: for use with Python via unittest",
		},
	},
})

-- Every shell step runs checked, with the crates in the build directory.
local opts = { check = true, env = { VER = version, COMMIT = commit, URL = "https://github.com/Canop/bacon" } }
local src = "bacon-" .. version

function prepare()
	-- The pinned tag, then the crates Cargo.lock names, so the build runs
	-- offline.
	cmd(
		[[
		rm -rf "bacon-$VER"
		git clone -q --depth 1 --branch "v$VER" "$URL" "bacon-$VER"
		test "$(git -C "bacon-$VER" rev-parse HEAD)" = "$COMMIT"
		export CARGO_HOME="$PWD/cargo-home"
		cd "bacon-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "bacon-$VER"
		cargo build --release --frozen
	]],
		opts
	)
end

function package()
	local build_bin = src .. "/target/release/bacon"
	zcp(build_bin, "${pkgstore}/bin/bacon")

	zdoc(src .. "/README.md")
	zdoc(src .. "/CHANGELOG.md")

	zlicense(src .. "/LICENSE")
end

function uninstall() end

function test()
	-- bacon is interactive; the staged bacon reports its version and, in a
	-- crate of the test's own, writes its default configuration.
	cmd(
		[[
		B="$BIN/bacon"
		"$B" --version | grep -qF "$VER"
		w="$(mktemp -d "$PWD/bacon-test.XXXXXX")"
		mkdir -p "$w/src"
		printf '[package]\nname = "zoi"\nversion = "0.1.0"\nedition = "2021"\n' > "$w/Cargo.toml"
		printf 'fn main() {}\n' > "$w/src/main.rs"
		(cd "$w" && "$B" --init)
		grep -q '^\[jobs' "$w/bacon.toml"
		rm -rf "$w"
	]],
		{ check = true, env = { BIN = LOCATION.PKGSTORE .. "/bin", VER = version } }
	)
	return true
end
