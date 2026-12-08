local version = ZOI.VERSION or "0.3.3"
local sha512 = "0117f71988d2c3c1b5e46d0778ce491a8ab9033f3afc9a9905b6d52d0e2adb59ee101667826281470e4c9de5178cbe966f4ecb2c7673e9644c7ca3508491bb49"
-- Upstream publishes no signatures. The release tarball is pinned by hash,
-- which matches Arch Linux's PKGBUILD (sha256) and Gentoo's Manifest
-- (sha512). Releases are grouped by major and minor version (v0.3).
local series = string.match(version, "^(%d+%.%d+)") or "0.3"

metadata({
	name = "libvterm",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Abstract library implementation of a VT220/xterm/ECMA-48 terminal emulator",
	website = "https://www.leonerd.org.uk/code/libvterm/",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Paul Evans",
		website = "https://www.leonerd.org.uk/",
	},
	bins = { "unterm", "vterm-ctrl", "vterm-dump" },
	provides = { "libvterm.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libvterm.so.0" },
		hints = { dnf = "libvterm", pacman = "libvterm" },
	},
	tags = { "c", "library", "terminal" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- libtool links the library.
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					-- Generates the character tables.
					"zoi:@core/perl",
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
local opts = {
	check = true,
	env = { VER = version, SERIES = series, SHA512 = sha512 },
}

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://launchpad.net/libvterm/trunk/v$SERIES/+download/libvterm-$VER.tar.gz" \
			-o "libvterm-$VER.tar.gz"
		echo "$SHA512  libvterm-$VER.tar.gz" | sha512sum -c -
		tar -xf "libvterm-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD.
	cmd(
		[[
		cd "libvterm-$VER"
		make PREFIX=/usr
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "libvterm-$VER" PREFIX=/usr DESTDIR="$ROOT" install
	]],
		opts
	)

	zlicense("libvterm-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libvterm.so"
		test -e "$ROOT/usr/include/vterm.h"
	]],
		opts
	)
	return true
end
