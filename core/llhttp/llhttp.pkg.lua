local version = ZOI.VERSION or "9.5.0"
local sha512 = "4b804780ad37364e7c2b58b6650d63a5b501cf15dbc85276e84ad7260620d5b94ea62fa355709d1a8246ddfd97b2bef25cacd82ffe50d09e5213cec5dd3f5ec8"
-- Upstream publishes no signature. Arch Linux clones the v<version> tag and
-- generates the C sources with npm (`make release`). Upstream publishes that
-- same generated tree as the release/v9.5.0 tag; this is GitHub's archive of
-- it (no npm, nor network access while building), pinned by hash.
-- The hash matches Gentoo's Manifest (sha512) for this archive.

metadata({
	name = "llhttp",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Port of http_parser to llparse",
	website = "https://llhttp.org",
	git = "https://github.com/nodejs/llhttp",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Fedor Indutny and the Node.js contributors",
		website = "https://github.com/nodejs/llhttp",
	},
	provides = { "libllhttp.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libllhttp.so.9.5" },
		hints = { pacman = "llhttp" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "http", "parser" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/nodejs/llhttp/archive/refs/tags/release/v$VER.tar.gz" \
			-o "llhttp-release-v$VER.tar.gz"
		echo "$SHA512  llhttp-release-v$VER.tar.gz" | sha512sum -c -
		tar -xf "llhttp-release-v$VER.tar.gz"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD (the build type is left to the
	-- project's default, RelWithDebInfo, as Arch does).
	cmd(
		[[
		cmake -B build -S "llhttp-release-v$VER" \
			-DBUILD_SHARED_LIBS=ON \
			-DCMAKE_INSTALL_PREFIX=/usr \
			-DCMAKE_INSTALL_LIBDIR=lib
		cmake --build build
	]],
		opts
	)
end

function package()
	cmd([[DESTDIR="$ROOT" cmake --install build]], opts)

	zlicense("llhttp-release-v" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		test -L "$ROOT/usr/lib/libllhttp.so"
		test -f "$ROOT/usr/include/llhttp.h"
		test -f "$ROOT/usr/lib/pkgconfig/libllhttp.pc"
	]],
		opts
	)
	return true
end
