local version = ZOI.VERSION or "0.2.14"
-- libdatrie releases are not signed. The hash matches Gentoo's Manifest and
-- Alpine Linux's APKBUILD.
local sha512 = "c5df387a1c9b5fae65eff69102651f4f054d873194d97faa8e329282353156fa4fb41a1ea771b24ade3f0ad2a548d85d7950a4aa6ed4e5c356bc504720e792d1"

metadata({
	name = "libdatrie",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Implementation of double-array structure for representing trie",
	website = "https://linux.thai.net/projects/libdatrie",
	git = "https://github.com/tlwg/libdatrie",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Theppitak Karoonboonyanan",
		website = "https://github.com/tlwg",
	},
	bins = { "trietool" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libdatrie.so.1" },
		hints = { dnf = "libdatrie", pacman = "libdatrie" },
	},
	provides = { "libdatrie.so" },
	tags = { "c", "library", "trie" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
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
			"https://github.com/tlwg/libdatrie/releases/download/v$VER/libdatrie-$VER.tar.xz" \
			-o "libdatrie-$VER.tar.xz"
		echo "$SHA512  libdatrie-$VER.tar.xz" | sha512sum -c -
		tar -xf "libdatrie-$VER.tar.xz"
	]],
		opts
	)
end

function build()
	-- Without the Doxygen API documentation (Arch Linux builds it).
	cmd(
		[[
		cd "libdatrie-$VER"
		./configure \
			--prefix=/usr \
			--sysconfdir=/etc \
			--localstatedir=/var \
			--disable-static \
			--disable-doxygen-doc
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "libdatrie-$VER"
		make DESTDIR="$ROOT" install
		rm -f "$ROOT"/usr/lib/*.la
	]],
		opts
	)
	zlicense("libdatrie-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libdatrie.so"
		test -x "$ROOT/usr/bin/trietool"
	]],
		opts
	)
	return true
end
