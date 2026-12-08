local version = ZOI.VERSION or "1.5.8.2"
-- Upstream names patch releases "1.5.8.pl02" (Arch Linux's 1.5.8.2); the
-- tarball unpacks into a directory without the patch level.
local base_version = version:match("^(%d+%.%d+%.%d+)")
local patch_level = version:match("^%d+%.%d+%.%d+%.(%d+)$")
local tarball_version = patch_level and string.format("%s.pl%02d", base_version, tonumber(patch_level)) or version
local sha512 = "ad602c4f3c635a9d982d3a902027b68a273105123967e5ef483f2fe7fd34966201aa3caf4a73dde4c5192f25af5e475ebbf9f160241d3f1a9dd76bbc3d5802d5"
-- Upstream signs releases with DSA/SHA-1 signatures, which Zoi's signature
-- policy (Sequoia's standard policy) rejects. The release tarball is pinned
-- by the hash instead, which matches Gentoo's Manifest and Fedora's sources
-- (sha512); the signature is made by Thomas Schmitt's key
-- (44BC9FD0D688EB007C4DD029E9CBDFC0ABC0A854).

metadata({
	name = "libisoburn",
	repo = "extra",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Frontend for libraries libburn & libisofs",
	website = "https://dev.lovelyhq.com/libburnia/libisoburn",
	git = "https://dev.lovelyhq.com/libburnia/libisoburn",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libburnia project",
		website = "https://dev.lovelyhq.com/libburnia",
	},
	bins = {
		"osirrox",
		"xorrecord",
		"xorriso",
		"xorriso-dd-target",
		"xorriso-tcltk",
		"xorrisofs",
	},
	provides = { "libisoburn.so", "xorriso", "xorriso-tcltk" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libisoburn.so.1" },
		hints = { dnf = "libisoburn", pacman = "libisoburn" },
	},
	tags = { "c", "library", "cli", "optical-disc", "iso" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@extra/libburn",
					"zoi:@extra/libisofs",
					"zoi:@core/make",
					"zoi:@core/readline",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
			"zoi:@core/readline",
			"zoi:@extra/libburn",
			"zoi:@extra/libisofs",
		},
		-- Arch Linux also lists tk for the xorriso-tcltk frontend, which
		-- Zoidberg does not package.
		optional = {
			"zoi:@core/sudo: for use with xorriso-dd-target",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = { VER = version, BASEVER = base_version, TARVER = tarball_version, SHA512 = sha512 },
}

function prepare()
	-- Arch Linux builds from the release-$TARVER git tag and runs
	-- autoreconf; upstream's release tarball of that version ships the
	-- generated build system instead.
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.libburnia-project.org/releases/libisoburn-$TARVER.tar.gz" \
			-o "libisoburn-$TARVER.tar.gz"
		echo "$SHA512  libisoburn-$TARVER.tar.gz" | sha512sum -c -
		tar -xf "libisoburn-$TARVER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "libisoburn-$BASEVER"
		./configure \
			--prefix=/usr \
			--enable-year2038 \
			--disable-static
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "libisoburn-$BASEVER" DESTDIR="$ROOT" install
	]],
		opts
	)

	zlicense("libisoburn-" .. base_version .. "/COPYING")
end

function test()
	-- The staged libraries, not ones the build host may have installed.
	cmd(
		[[
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/xorriso" -version
	]],
		{ check = true }
	)
	return true
end
