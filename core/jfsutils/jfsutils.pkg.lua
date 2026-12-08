local version = ZOI.VERSION or "1.1.15"
local sha512 =
	"fa8ba7f4997471da3e6ea7239564f3395046222cfbb2b10e37b24ad0bd107b7eadbb51ce328d89d193034360b4035ca5e0e5b0b416a74483d7a2c0a2b9c65858"
-- Upstream publishes no signature; the release tarball, as Arch Linux uses
-- it, is pinned by hash. The hash matches Gentoo's Manifest (sha512).

metadata({
	name = "jfsutils",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "JFS filesystem utilities",
	website = "https://jfs.sourceforge.net",
	-- The sources say "version 2 of the License, or (at your option) any
	-- later version" (Arch Linux lists GPL-3.0-or-later).
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "IBM",
		website = "https://jfs.sourceforge.net",
	},
	bins = {
		"fsck.jfs",
		"jfs_debugfs",
		"jfs_fsck",
		"jfs_fscklog",
		"jfs_logdump",
		"jfs_mkfs",
		"jfs_tune",
		"mkfs.jfs",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "fsck.jfs" },
		hints = { dnf = "jfsutils", pacman = "jfsutils" },
	},
	tags = { "c", "cli", "filesystem", "jfs" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/util-linux",
				},
			},
		},
	},
	runtime = {
		-- Arch Linux lists util-linux, from before its libraries were split
		-- out; the tools link only libuuid.
		required = {
			"zoi:@core/glibc",
			"zoi:@core/util-linux:libs",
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
			"https://jfs.sourceforge.net/project/pub/jfsutils-$VER.tar.gz" \
			-o "jfsutils-$VER.tar.gz"
		echo "$SHA512  jfsutils-$VER.tar.gz" | sha512sum -c -
		tar -xf "jfsutils-$VER.tar.gz"

		# Arch Linux's patches: missing includes, <sys/sysmacros.h> for
		# major()/minor(), GCC 10's -fno-common and constant format strings.
		cd "jfsutils-$VER"
		for p in missing-includes sysmacros gcc10 format-security-errors; do
			patch -p1 -i "$PKGLUADIR/patches/jfsutils-1.1.15-$p.patch"
		done
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD.
	cmd(
		[[
		cd "jfsutils-$VER"
		./configure --prefix=/usr --sbindir=/usr/bin
		make
		make check
	]],
		opts
	)
end

function package()
	cmd([[make -C "jfsutils-$VER" DESTDIR="$ROOT" install]], opts)

	zlicense("jfsutils-" .. version .. "/COPYING")
end

function test()
	cmd([["$ROOT/usr/bin/mkfs.jfs" -V]], opts)
	return true
end
