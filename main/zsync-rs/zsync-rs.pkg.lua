local version = ZOI.VERSION or "0.3.0"
local sh = REQUIRE("sh")
-- Upstream's crate from crates.io, which carries the Cargo.lock that pins
-- every other crate. The hash is the one the crates.io index publishes.
-- Upstream signs nothing.
local sha256 = "ba13742b9f167fc1db3098773872757a599151919a9c2a268e3157b732470255"

-- zsync-rs, a zsync client in Rust: it downloads only the parts of a new
-- file that an old copy lacks. AppManager (@main/appmanager) updates
-- AppImages with it. The programs are installed as zsync-rs and
-- zsyncmake-rs: AppManager looks for the first name, and the plain ones
-- belong to the original zsync.

metadata({
	name = "zsync-rs",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Efficient file transfer using the rsync algorithm over HTTP",
	website = "https://github.com/QaidVoid/zsync-rs",
	git = "https://github.com/QaidVoid/zsync-rs",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Rabindra Dhakal",
		website = "https://github.com/QaidVoid",
	},
	bins = { "zsync-rs", "zsyncmake-rs" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		commands = { "zsync-rs" },
	},
	tags = { "rust", "cli", "download", "delta", "zsync" },
	sources = {
		{
			url = "https://static.crates.io/crates/zsync-rs/zsync-rs-" .. version .. ".crate",
			sha256 = sha256,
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

local src = "zsync-rs-" .. version

-- The crates in the build directory; debug information kept for the debug
-- sub-package.
local build_env = [[
	export CARGO_HOME="$PWD/cargo-home"
	export CARGO_PROFILE_RELEASE_DEBUG=2
	export CARGO_PROFILE_RELEASE_STRIP=false
	export CFLAGS="${CFLAGS:-} -ffat-lto-objects"
	cd "$SRC"
]]

function prepare()
	sh.run([[tar -xf "$SRC.crate"]], { SRC = src })
	sh.run(build_env .. [[
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]], { SRC = src })
end

function build()
	sh.run(build_env .. [[
		cargo build --frozen --release
	]], { SRC = src })
end

function package()
	sh.run([[
		install -Dm755 "$SRC/target/release/zsync" "$ROOT/usr/bin/zsync-rs"
		install -Dm755 "$SRC/target/release/zsyncmake" "$ROOT/usr/bin/zsyncmake-rs"
	]], { SRC = src })
	zdoc(src .. "/README.md")
	zlicense(src .. "/LICENSE")
end

function test()
	-- The control file made by the staged zsyncmake names the file, its
	-- length and its SHA-1. A download needs an HTTP server with range
	-- requests, so the client only has to know the options AppManager uses.
	sh.run([[
		bin="$ROOT/usr/bin"
		t="$(mktemp -d "$PWD/zsync-test.XXXXXX")"
		seq 50000 > "$t/file"
		"$bin/zsyncmake-rs" -u http://localhost/file -o "$t/file.zsync" "$t/file"
		grep -aqx "Filename: file" "$t/file.zsync"
		grep -aqx "Length: $(stat -c %s "$t/file")" "$t/file.zsync"
		grep -aqx "SHA-1: $(sha1sum "$t/file" | cut -d' ' -f1)" "$t/file.zsync"
		"$bin/zsync-rs" --help > "$t/help"
		for o in --json --input --output; do
			grep -qF -e "$o" "$t/help"
		done
		rm -r "$t"
	]])
	return true
end
