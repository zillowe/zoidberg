local version = ZOI.VERSION or "2.1.0"
-- Upstream publishes no source tarball or signature (only a vendored-crates
-- archive). This is GitHub's archive of the v2.1.0 tag, pinned by hash; it
-- matches Fedora's sources and Alpine Linux's APKBUILD (sha512). The crates
-- come from crates.io, locked by Cargo.lock.
local sha512 =
	"7f5b7d1823e607b19cedfe8a4f0c42616603f491c311674a998cd10df2da9d9c087d02d3ca045eb842c9bdcaeb0aaca022985a2aae9513927774ea741ca854aa"

-- aardvark-dns, the DNS server netavark starts for container networks (so
-- containers find each other by name), as Arch Linux builds it: with all
-- features, in /usr/lib/podman.

metadata({
	name = "aardvark-dns",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Authoritative DNS server for A/AAAA container records",
	website = "https://github.com/containers/aardvark-dns",
	git = "https://github.com/containers/aardvark-dns",
	-- As Fedora: aardvark-dns is Apache-2.0; the crates linked in add MIT
	-- and Zlib.
	license = "Apache-2.0 AND MIT AND Zlib",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Containers Organization",
		website = "https://github.com/containers/aardvark-dns",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "aardvark-dns", pacman = "aardvark-dns", apt = "aardvark-dns" },
	},
	tags = { "rust", "containers", "dns", "networking" },
	sources = {
		{
			url = "https://github.com/containers/aardvark-dns/archive/v"
				.. version
				.. "/aardvark-dns-"
				.. version
				.. ".tar.gz",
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
					"zoi:@core/gcc",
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

local src = "aardvark-dns-" .. version
-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { SRC = src, VER = version } }
local cargo_env = [[
	export CARGO_HOME="$PWD/cargo-home"
]]

function prepare()
	cmd(
		cargo_env .. [[
		cd "$SRC"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		cargo_env .. [[
		cd "$SRC"
		cargo build --frozen --release --all-features
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "$SRC"
		install -Dm755 target/release/aardvark-dns -t "$ROOT/usr/lib/podman/"
		install -Dm644 README.md -t "$ROOT/usr/share/doc/aardvark-dns/"
	]],
		opts
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's unit tests (as Arch Linux's check()), then the staged
	-- server reports its version.
	cmd(
		cargo_env .. [[
		cd "$SRC"
		cargo test --frozen --all-features
		"$ROOT/usr/lib/podman/aardvark-dns" --version | grep -qF "$VER"
	]],
		opts
	)
	return true
end
