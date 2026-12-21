local version = ZOI.VERSION or "3.3.2"
local files = REQUIRE("files")
local sh = REQUIRE("sh")
-- Upstream publishes no signature. The source is GitHub's archive of the
-- libdovi tag in dovi_tool's repository; the hash matches Alpine Linux's
-- APKBUILD (sha512). Arch Linux packages 3.4.0 from git, with no published
-- tarball hash.
local sha512 =
	"5883c9cb1106b41d3c5280685f0a30ee6e0edd6d9410c31d8669d9ad0da0fecc63840e1b5f20b5ab32637ccd946b06064da66185f2b7856fc6be23cd9830dc1a"

-- As Arch Linux builds it: the dolby_vision crate's C library (cargo-c),
-- LTO with one codegen unit, shared only, with upstream's tests.
-- core/libplacebo links it (Dolby Vision RPU metadata).

metadata({
	name = "libdovi",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library to read and write Dolby Vision metadata",
	website = "https://github.com/quietvoid/dovi_tool",
	git = "https://github.com/quietvoid/dovi_tool",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "quietvoid and the dovi_tool contributors",
		website = "https://github.com/quietvoid/dovi_tool",
	},
	-- main: libdovi.so.3
	-- dev: the headers, libdovi.so and the pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libdovi.so" },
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
			libs = { "libdovi.so.3" },
			hints = { dnf = "libdovi", pacman = "libdovi", apt = "libdovi3" },
		},
	},
	tags = { "rust", "library", "video", "hdr" },
	sources = {
		{
			url = "https://github.com/quietvoid/dovi_tool/archive/refs/tags/libdovi-" .. version .. ".tar.gz",
			name = "libdovi-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cargo-c",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/rust",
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
				},
			},
			dev = {
				required = {
					"zoi:@core/libdovi",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = {
		VER = version,
		CARGO_PROFILE_RELEASE_LTO = "true",
		CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "1",
	},
}

function prepare()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "dovi_tool-libdovi-$VER/dolby_vision"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "dovi_tool-libdovi-$VER/dolby_vision"
		cargo cbuild --release --frozen --prefix=/usr --libdir=/usr/lib --library-type cdylib
	]],
		opts
	)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files.
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "dovi_tool-libdovi-$VER/dolby_vision"
		cargo cinstall --release --frozen --prefix=/usr --libdir=/usr/lib --library-type cdylib --destdir "$ROOT"
	]],
		opts
	)
	if sub == "main" then
		files.keep({ "usr/lib/libdovi.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libdovi.so", "usr/lib/pkgconfig" })
	end

	zlicense("dovi_tool-libdovi-" .. version .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- library's soname and its C API.
		main = [[
			export CARGO_HOME="$PWD/cargo-home"
			(cd "dovi_tool-libdovi-$VER/dolby_vision" && cargo test --release --frozen --all-features)
			readelf -d "$ROOT"/usr/lib/libdovi.so.3.* | grep -q 'SONAME.*libdovi.so.3'
			readelf -Ws --dyn-syms "$ROOT"/usr/lib/libdovi.so.3.* | grep -q ' dovi_parse_rpu$'
		]],
		dev = [[
			test -f "$ROOT/usr/include/libdovi/rpu_parser.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion dovi)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
