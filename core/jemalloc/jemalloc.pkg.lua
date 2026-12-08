local version = ZOI.VERSION or "5.4.0"
local sha512 = "a6771bdc3f066fc458d4723cee3018b445b966a96013074b6aa5ee685e9991ca8a20473ee069c9f4b5912b1ed74a705b059f5c19b4e57c3035d428f055b4d7fd"
-- Upstream publishes no signature. Arch Linux builds the 5.4.0 git tag; this
-- is upstream's release tarball of that tag (it adds the VERSION file the
-- tag's configure reads), pinned by hash. The hash matches Gentoo's Manifest.

metadata({
	name = "jemalloc",
	repo = "core",
	version = version,
	-- As in Arch Linux, whose earlier jemalloc versions had a larger number.
	epoch = 1,
	revision = "1",
	debug = { sub_package = true },
	description = "General-purpose scalable concurrent malloc implementation",
	website = "https://jemalloc.net/",
	git = "https://github.com/jemalloc/jemalloc",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jason Evans and the jemalloc contributors",
		website = "https://github.com/jemalloc/jemalloc",
	},
	bins = { "jemalloc-config", "jemalloc.sh", "jeprof" },
	provides = { "libjemalloc.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libjemalloc.so.2" },
		hints = { dnf = "jemalloc", pacman = "jemalloc" },
	},
	tags = { "c", "library", "memory-allocator" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- autoconf for autoreconf, as Arch Linux runs it
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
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
		optional = {
			"zoi:@core/perl: for jeprof",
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
			"https://github.com/jemalloc/jemalloc/releases/download/$VER/jemalloc-$VER.tar.bz2" \
			-o "jemalloc-$VER.tar.bz2"
		echo "$SHA512  jemalloc-$VER.tar.bz2" | sha512sum -c -
		tar -xf "jemalloc-$VER.tar.bz2"
		cd "jemalloc-$VER"
		autoreconf -fi
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD.
	cmd(
		[[
		cd "jemalloc-$VER"
		./configure \
			--enable-prof \
			--enable-autogen \
			--disable-static \
			--prefix=/usr
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd([[make -C "jemalloc-$VER" DESTDIR="$ROOT" install]], opts)

	zlicense("jemalloc-" .. version .. "/COPYING")
end

function test()
	cmd([["$ROOT/usr/bin/jemalloc-config" --version]], opts)
	return true
end
