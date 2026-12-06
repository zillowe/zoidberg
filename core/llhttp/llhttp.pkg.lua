local version = ZOI.VERSION or "9.3.1"
local sha512 = "725332e20aace7215c3cb7a4973e6fe72e6ed80c451c513c4caade0f8e5a276e0725733637fe30c6e3312a68fba3dcdad50ab2f17f52d4120dbecef970fa4e70"
-- Upstream publishes no signature. Arch Linux clones the v9.3.1 tag and
-- generates the C sources with npm (`make release`). Upstream publishes that
-- same generated tree as the release/v9.3.1 tag; this is GitHub's archive of
-- it (no npm, nor network access while building), pinned by hash.
-- Gentoo skipped 9.3.1; the hash matches FreeBSD's www/llhttp distinfo
-- (sha256) for this archive.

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
		libs = { "libllhttp.so.9.3" },
		hints = { pacman = "llhttp" },
	},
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
