local version = ZOI.VERSION or "1.5.8.2"
-- Upstream names patch releases "1.5.8.pl02" (Arch Linux's 1.5.8.2); the
-- tarball unpacks into a directory without the patch level.
local base_version = version:match("^(%d+%.%d+%.%d+)")
local patch_level = version:match("^%d+%.%d+%.%d+%.(%d+)$")
local tarball_version = patch_level and string.format("%s.pl%02d", base_version, tonumber(patch_level)) or version
local sha512 = "0b582bc6e6bfe181be5ccbff8c54ec231a2e6ef5fdc654383b55717fa9a19fe7a3151dd40d0c67bc0455b77b9def260887f1ce7bb3035426b5e4d3aafa08265c"
-- Upstream signs releases with DSA/SHA-1 signatures, which Zoi's signature
-- policy (Sequoia's standard policy) rejects. The release tarball is pinned
-- by the hash instead, which matches Gentoo's Manifest and Fedora's sources
-- (sha512); the signature is made by Thomas Schmitt's key
-- (44BC9FD0D688EB007C4DD029E9CBDFC0ABC0A854).

metadata({
	name = "libisofs",
	repo = "extra",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library to pack up hard disk files and directories into a ISO 9660 disk image",
	website = "https://dev.lovelyhq.com/libburnia/libisofs",
	git = "https://dev.lovelyhq.com/libburnia/libisofs",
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
	provides = { "libisofs.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libisofs.so.6" },
		hints = { dnf = "libisofs", pacman = "libisofs" },
	},
	tags = { "c", "library", "iso" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/acl",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/acl",
			"zoi:@core/glibc",
			"zoi:@core/zlib",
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
			"https://files.libburnia-project.org/releases/libisofs-$TARVER.tar.gz" \
			-o "libisofs-$TARVER.tar.gz"
		echo "$SHA512  libisofs-$TARVER.tar.gz" | sha512sum -c -
		tar -xf "libisofs-$TARVER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "libisofs-$BASEVER"
		./configure \
			--prefix=/usr \
			--enable-libacl \
			--enable-xattr \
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
		make -C "libisofs-$BASEVER" DESTDIR="$ROOT" install
	]],
		opts
	)

	zlicense("libisofs-" .. base_version .. "/COPYING")
end

function test()
	-- A library without programs: check the staged library and headers.
	cmd(
		[[
		test -L "$ROOT/usr/lib/libisofs.so"
		test -f "$ROOT/usr/lib/libisofs.so.6"
		test -f "$ROOT/usr/include/libisofs/libisofs.h"
		test -f "$ROOT/usr/lib/pkgconfig/libisofs-1.pc"
	]],
		{ check = true }
	)
	return true
end
