local version = ZOI.VERSION or "1.9.8"
-- Upstream does not sign releases. This is the GitHub archive of the tag;
-- the hash matches Arch Linux's PKGBUILD and Gentoo's Manifest.
local sha512 = "849957d9c87edc1d375698a9ea2709b7304cabc2b05ba180dc09f68653e32316e1ae4fe0108ab63ec7b56d255ccbc6ccf8715cf8396c1438edda775bec74b05b"

metadata({
	name = "jsoncpp",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C++ library for interacting with JSON",
	website = "https://github.com/open-source-parsers/jsoncpp",
	git = "https://github.com/open-source-parsers/jsoncpp",
	license = "MIT OR LicenseRef-Public-Domain",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The JsonCpp authors",
		website = "https://github.com/open-source-parsers/jsoncpp",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libjsoncpp.so.27" },
		hints = { pacman = "jsoncpp" },
	},
	provides = { "libjsoncpp.so" },
	tags = { "cpp", "library", "json" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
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
			"https://github.com/open-source-parsers/jsoncpp/archive/$VER/jsoncpp-$VER.tar.gz" \
			-o "jsoncpp-$VER.tar.gz"
		echo "$SHA512  jsoncpp-$VER.tar.gz" | sha512sum -c -
		tar -xf "jsoncpp-$VER.tar.gz"
		echo "$VER" > "jsoncpp-$VER/version"
	]],
		opts
	)
end

function build()
	-- The shared and the static library, as Arch Linux builds them. The API
	-- documentation (Arch Linux's jsoncpp-doc) needs Doxygen and Graphviz,
	-- and is not built.
	cmd(
		[[
		cd "jsoncpp-$VER"
		for kind in shared static; do
			rm -rf "build-$kind"
			meson setup \
				--prefix /usr \
				--libexecdir lib \
				--sbindir bin \
				--buildtype plain \
				--auto-features enabled \
				--wrap-mode nodownload \
				-D b_pie=true \
				--default-library "$kind" \
				"build-$kind"
			meson compile -C "build-$kind"
		done
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "jsoncpp-$VER"
		meson install -C build-shared --destdir "$ROOT"
		meson install -C build-static --destdir "$ROOT"
		# Broken CMake config, removed as Arch Linux does:
		# https://github.com/open-source-parsers/jsoncpp/issues/1568
		rm -rf "$ROOT/usr/lib/cmake"
	]],
		opts
	)
	zdoc("jsoncpp-" .. version .. "/README.md")
	zlicense("jsoncpp-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		test -f "$ROOT/usr/include/json/json.h"
		test -e "$ROOT/usr/lib/libjsoncpp.so"
		test -f "$ROOT/usr/lib/libjsoncpp.a"
	]],
		opts
	)
	return true
end
