local version = ZOI.VERSION or "0.19"
local sha512 = "e373559ab029deada3a3b350f626d8975ef6ebb7b40d50a8b4d0284323368b13f6976d3611f52e34d0a824134ea6d0519d56041140e5d1911c0fbc1b84167f37"
-- Upstream publishes the release tarball without a signature or checksum;
-- its contents were compared with the json-c-0.19-20260627 tag when this
-- hash was recorded.

metadata({
	name = "json-c",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "JSON implementation in C",
	website = "https://github.com/json-c/json-c",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "json-c contributors",
		website = "https://github.com/json-c/json-c",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libjson-c.so.5" },
		hints = { dnf = "json-c", pacman = "json-c" },
	},
	tags = { "c", "library", "json" },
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
	local tarball = "json-c-" .. version .. ".tar.gz"
	cmd(
		[[
		fetch() {
			for base in \
				"https://s3.amazonaws.com/json-c_releases/releases"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "json-c-$VER.tar.gz"
		echo "$SHA512  json-c-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	cmd([[tar -xf "json-c-$VER.tar.gz"]], opts)
end

function build()
	cmd(
		[[
		cd "json-c-$VER"
		cmake -S . -B _build -G Ninja \
			-DCMAKE_BUILD_TYPE=None \
			-DCMAKE_INSTALL_PREFIX=/usr \
			-DCMAKE_INSTALL_LIBDIR=lib \
			-DBUILD_STATIC_LIBS=OFF \
			-DENABLE_RDRAND=OFF \
			-DENABLE_THREADING=ON
		cmake --build _build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "json-c-$VER"
		DESTDIR="$ROOT" cmake --install _build
	]],
		opts
	)

	zlicense("json-c-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libjson-c.so.5"
		test -e "$ROOT/usr/lib/libjson-c.so"
		test -f "$ROOT/usr/include/json-c/json.h"
		test -f "$ROOT/usr/lib/pkgconfig/json-c.pc"
		nm -D --defined-only "$ROOT/usr/lib/libjson-c.so.5" | grep -qw json_tokener_parse
	]],
		opts
	)
	return true
end
