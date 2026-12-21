local version = ZOI.VERSION or "1.1.15"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"fa8ba7f4997471da3e6ea7239564f3395046222cfbb2b10e37b24ad0bd107b7eadbb51ce328d89d193034360b4035ca5e0e5b0b416a74483d7a2c0a2b9c65858"
-- Upstream publishes no signature; the release tarball, as Arch Linux uses
-- it, is pinned by hash. The hash matches Gentoo's Manifest (sha512).

-- As Arch Linux builds it, with its patches and upstream's check.

metadata({
	name = "jfsutils",
	repo = "core",
	version = version,
	revision = "2",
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
	sources = {
		{
			url = "https://jfs.sourceforge.net/project/pub/jfsutils-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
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

local src = "jfsutils-" .. version

function prepare()
	-- Arch Linux's patches: missing includes, <sys/sysmacros.h> for
	-- major()/minor(), GCC 10's -fno-common and constant format strings.
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			for p in missing-includes sysmacros gcc10 format-security-errors; do
				patch -p1 -i "$PKGLUADIR/patches/jfsutils-1.1.15-$p.patch"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	-- Arch Linux's options.
	autotools.configure(src, { "--sbindir=/usr/bin" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's check, as Arch Linux runs it (moved from build()); then
	-- the staged tools make a JFS file system in an image file, check it,
	-- and read its label back.
	autotools.check(src)
	sh.run([[
		B="$ROOT/usr/bin"
		"$B/mkfs.jfs" -V 2>&1 | grep -q '1\.1\.15'
		w="$(mktemp -d "$PWD/jfs-test.XXXXXX")"
		truncate -s 64M "$w/fs.img"
		"$B/mkfs.jfs" -q -L zoitest "$w/fs.img"
		"$B/fsck.jfs" -n "$w/fs.img"
		"$B/jfs_tune" -l "$w/fs.img" | grep -q 'zoitest'
		rm -rf "$w"
	]])
	return true
end
