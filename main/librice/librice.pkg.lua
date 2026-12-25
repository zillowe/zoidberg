local version = ZOI.VERSION or "0.4.3"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Arch Linux builds the git tag (its b2sum is of the git checkout, not of
-- an archive) and no distribution pins an archive of the repository. The
-- two crates with C libraries, rice-proto and rice-io, are built from their
-- crates.io releases instead (the same sources the tag holds, each with its
-- Cargo.lock), pinned by the sha256 crates.io's index publishes for them.
-- Upstream publishes no signature.
local crates = {
	{ "rice-proto", "317f44f4204b7b156ad8eb1986501b2b3f5f2f61d52376f245c2611caf8298ac" },
	{ "rice-io", "8c74248b0a924f80614da29ceb6194f0d94bb41e539cb63e87e3dd1bae620047" },
}

-- A sans-IO ICE (RFC 8445) implementation in Rust, with its C libraries
-- (cargo-c): librice-proto (the protocol state machines, TURN over OpenSSL
-- and rustls) and librice-io (sockets and timers for them). WebKitGTK's
-- WebRTC uses them. As Arch Linux builds it: shared libraries only, LTO with
-- one codegen unit, the system OpenSSL.
--   main: librice-proto.so.0 and librice-io.so.0
--   dev:  the headers, the .so links and the pkg-config files

local sources = {}
for _, c in ipairs(crates) do
	table.insert(sources, {
		url = "https://static.crates.io/crates/" .. c[1] .. "/" .. version .. "/download",
		name = c[1] .. "-" .. version .. ".tar.gz",
		sha256 = c[2],
	})
end

metadata({
	name = "librice",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Sans-IO implementation of ICE (RFC 8445) in Rust, with C libraries",
	website = "https://github.com/ystreet/librice",
	git = "https://github.com/ystreet/librice",
	license = "Apache-2.0 OR MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Matthew Waters",
		website = "https://github.com/ystreet/librice",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "librice-proto.so", "librice-io.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "librice-proto.so.0", "librice-io.so.0" },
			hints = { pacman = "librice" },
		},
	},
	tags = { "rust", "library", "network", "webrtc", "ice" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cargo-c",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
					"zoi:@core/rust-bindgen",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/openssl",
				},
			},
			dev = {
				required = {
					"zoi:@main/librice",
				},
			},
		},
	},
})

-- As Arch Linux: LTO with one codegen unit, OpenSSL not vendored, the
-- crates' C libraries built shared only.
local env = {
	VER = version,
	CARGO_PROFILE_RELEASE_LTO = "true",
	CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "1",
	OPENSSL_NO_VENDOR = "1",
}
local cargo_c = "--release --frozen --prefix=/usr --libdir=/usr/lib --library-type cdylib"

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			export CARGO_HOME="$PWD/cargo-home"
			host="$(rustc -vV | sed -n 's/host: //p')"
			for c in rice-proto rice-io; do
				(cd "$c-$VER" && cargo fetch --locked --target "$host")
			done
		]],
			env
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			export CARGO_HOME="$PWD/cargo-home"
			for c in rice-proto rice-io; do
				(cd "$c-$VER" && cargo cbuild ]] .. cargo_c .. [[)
			done
		]],
			env
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files.
	sh.run(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		for c in rice-proto rice-io; do
			(cd "$c-$VER" && cargo cinstall ]] .. cargo_c .. [[ --destdir "$ROOT")
		done
	]],
		env
	)
	if sub == "main" then
		files.keep({ "usr/lib/librice-proto.so.*", "usr/lib/librice-io.so.*" })
	elseif sub == "dev" then
		files.keep({
			"usr/include/rice",
			"usr/lib/librice-proto.so",
			"usr/lib/librice-io.so",
			"usr/lib/pkgconfig",
		})
	end

	-- The crates carry no licence text: upstream's, from the v0.4.3 tag.
	zlicense("${pkgluadir}/files/LICENSE-MIT", "LICENSE-MIT")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's unit tests of both crates (Arch Linux runs none), then
		-- the staged libraries' sonames and C entry points.
		main = [[
			export CARGO_HOME="$PWD/cargo-home"
			for c in rice-proto rice-io; do
				(cd "$c-$VER" && cargo test --release --frozen --lib)
			done
			for c in proto io; do
				readelf -d "$ROOT"/usr/lib/librice-$c.so.0.* | grep -q "SONAME.*librice-$c.so.0"
			done
			readelf -Ws --dyn-syms "$ROOT"/usr/lib/librice-proto.so.0.* | grep -q ' rice_agent_new$'
			readelf -d "$ROOT"/usr/lib/librice-proto.so.0.* | grep -q 'libssl'
		]],
		dev = [[
			test -f "$ROOT/usr/include/rice/rice-proto.h"
			test -f "$ROOT/usr/include/rice/rice-io.h"
			for pc in rice-proto rice-io; do
				test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion "$pc")" = "$VER"
			done
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], env)
	end
	return true
end
