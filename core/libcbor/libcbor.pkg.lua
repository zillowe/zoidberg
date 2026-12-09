local version = ZOI.VERSION or "0.15.1"
-- Upstream publishes no release tarball of its own, so this is GitHub's
-- archive of the v0.15.1 tag (as Arch Linux and Alpine Linux use for their
-- versions). No distribution had a hash for 0.15.1 yet: it was computed
-- from a download when this recipe was written.
local sha512 = "64a16aa06dec73ee259316bea5a130357a26dc9a23f251af75bd3107fd585bcc742e1bf7af62e2d59f66a38fbfbc751d0f63bbba4a57395769a653595e1ce8bf"

metadata({
	name = "libcbor",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C library for parsing and generating CBOR, the general-purpose schema-less binary data format",
	website = "https://github.com/PJK/libcbor",
	git = "https://github.com/PJK/libcbor",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Pavel Kalvoda and the libcbor contributors",
		website = "https://github.com/PJK/libcbor",
	},
	provides = { "libcbor.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libcbor.so.0.15" },
		hints = { dnf = "libcbor", pacman = "libcbor" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "cbor", "serialization" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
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
			"https://github.com/PJK/libcbor/archive/refs/tags/v$VER.tar.gz" \
			-o "libcbor-$VER.tar.gz"
		echo "$SHA512  libcbor-$VER.tar.gz" | sha512sum -c -
		tar -xf "libcbor-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD, except the unit tests: they
	-- need CMocka, which Zoidberg lacks. The examples are not installed
	-- and are not built either.
	cmd(
		[[
		cmake -S "libcbor-$VER" -B build -G Ninja \
			-DCMAKE_BUILD_TYPE=None \
			-DCMAKE_INSTALL_PREFIX=/usr \
			-DCMAKE_INSTALL_LIBDIR=lib \
			-Wno-dev \
			-DBUILD_SHARED_LIBS=ON \
			-DWITH_EXAMPLES=OFF \
			-DWITH_TESTS=OFF
		cmake --build build
	]],
		opts
	)
end

function package()
	cmd([[DESTDIR="$ROOT" cmake --install build]], opts)

	local src = "libcbor-" .. version
	zlicense(src .. "/LICENSE.md")
	zdoc(src .. "/README.md")
	zdoc(src .. "/CHANGELOG.md")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libcbor.so.0.15"
		test -e "$ROOT/usr/lib/libcbor.so"
		test -f "$ROOT/usr/include/cbor.h"
		test -f "$ROOT/usr/lib/pkgconfig/libcbor.pc"
		nm -D --defined-only "$ROOT/usr/lib/libcbor.so.0.15" | grep -qw cbor_load
	]],
		opts
	)
	return true
end
