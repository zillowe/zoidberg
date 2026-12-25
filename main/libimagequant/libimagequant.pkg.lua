local version = ZOI.VERSION or "4.4.1"
local files = REQUIRE("files")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Alpine Linux's APKBUILD
-- (SHA512; Arch Linux lists the SHA256 of the same archive). Upstream signs
-- nothing. The tag has no Cargo.lock: Alpine Linux's (beside this recipe,
-- its hash matching the APKBUILD's) pins the crates, where Arch Linux
-- resolves them afresh.
local sha512 =
	"119fea902fab1e0b104aa91a319c612de01c1aa6ccada518db1c36545d2552f8416b3b1ec59a53923004a002f0560f7c3a906b3911d2ad817abf008f34d122a8"
local lock_sha512 =
	"8cb83fa6428fd826f3af36e67163098dacafe4ba064a7c5c2ecf86045148a882a43eb36cc895eee3d405ae41591a8cda60b23a9a0ae217be1bf9db782fb76f24"

-- libimagequant, high-quality palette quantisation (the library behind
-- pngquant), as Arch Linux builds it: the imagequant-sys crate's C library
-- through cargo-c, LTO with one codegen unit, shared only, with upstream's
-- tests. libvips (palette PNG/GIF) and gd quantise with it.
--   main: libimagequant.so.0.4
--   dev:  the header, .so link and pkg-config file

metadata({
	name = "libimagequant",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for high-quality conversion of RGBA images to 8-bit indexed-color (palette) images",
	website = "https://pngquant.org/lib/",
	git = "https://github.com/ImageOptim/libimagequant",
	license = "GPL-3.0-or-later AND ISC AND BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kornel Lesiński",
		website = "https://pngquant.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libimagequant.so" },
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
			libs = { "libimagequant.so.0.4" },
			hints = { dnf = "libimagequant", pacman = "libimagequant" },
		},
	},
	tags = { "rust", "library", "image", "png" },
	sources = {
		{
			url = "https://github.com/ImageOptim/libimagequant/archive/" .. version .. ".tar.gz",
			name = "libimagequant-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{
			path = "Cargo.lock",
			sha512 = lock_sha512,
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
					"zoi:@main/libimagequant",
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
		cp Cargo.lock "libimagequant-$VER/Cargo.lock"
		cd "libimagequant-$VER/imagequant-sys"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "libimagequant-$VER/imagequant-sys"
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
		cd "libimagequant-$VER/imagequant-sys"
		cargo cinstall --release --frozen --prefix=/usr --libdir=/usr/lib --library-type cdylib --destdir "$ROOT"
	]],
		opts
	)
	if sub == "main" then
		files.keep({ "usr/lib/libimagequant.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libimagequant.so", "usr/lib/pkgconfig" })
	end

	zlicense("libimagequant-" .. version .. "/COPYRIGHT")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check(), cargo ctest), then
		-- the staged library's soname and C API.
		main = [[
			export CARGO_HOME="$PWD/cargo-home"
			(cd "libimagequant-$VER/imagequant-sys" && cargo ctest --release --frozen)
			readelf -d "$ROOT"/usr/lib/libimagequant.so.0.* | grep -q 'SONAME.*libimagequant.so.0.4'
			readelf -Ws --dyn-syms "$ROOT"/usr/lib/libimagequant.so.0.* | grep -q ' liq_attr_create$'
		]],
		dev = [[
			test -f "$ROOT/usr/include/libimagequant.h"
			# The file carries the C crate's own version.
			sysver="$(sed -n 's/^version = "\(.*\)"$/\1/p' "libimagequant-$VER/imagequant-sys/Cargo.toml" | head -n 1)"
			test -n "$sysver"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion imagequant)" = "$sysver"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
