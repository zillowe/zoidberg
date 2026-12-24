local version = ZOI.VERSION or "2.3.1"
-- GitHub's archive of the v2.3.1 tag, which upstream signs (the signature
-- is a release asset). Arch Linux's SourceForge tarball is refused (403) to
-- CI runners. No distribution publishes a sha512 of the archive; it was
-- computed from it after the signature verified against the key below.
local sha512 =
	"a220b6973b47eaca916e6dc4e23f82e3a7ab146e687c286b9b13791fd62d01231a4e65fdfbd1988a9a576a873842ad6fd7067f56fd7a06fcf8052adfd62e50ee"
-- Release signing key (Ryusuke Konishi). Arch Linux does not check the
-- signature; the key is the one Fedora verifies nilfs-utils releases with.
local signing_key = "6147BCD96F8AA0C3527DFF3C8B055AE86DEFF458"

metadata({
	name = "nilfs-utils",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A log-structured file system supporting continuous snapshotting (userspace utils)",
	website = "https://nilfs.sourceforge.io/",
	git = "https://github.com/nilfs-dev/nilfs-utils",
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ryusuke Konishi and the NILFS developers",
		website = "https://nilfs.sourceforge.io/",
	},
	bins = {
		"chcp",
		"dumpseg",
		"lscp",
		"lssu",
		"mkcp",
		"rmcp",
		"mkfs.nilfs2",
		"mount.nilfs2",
		"umount.nilfs2",
		"nilfs_cleanerd",
		"nilfs-clean",
		"nilfs-resize",
		"nilfs-tune",
	},
	provides = { "libnilfs.so", "libnilfsgc.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libnilfs.so.3", "libnilfsgc.so.3" },
		hints = { pacman = "nilfs-utils" },
	},
	backup = {
		"${usrroot}/etc/nilfs_cleanerd.conf",
	},
	tags = { "c", "cli", "filesystem", "nilfs" },
	sources = {
		{
			url = "https://github.com/nilfs-dev/nilfs-utils/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "nilfs-utils-" .. version .. ".tar.gz",
			sha512 = sha512,
			sig = "https://github.com/nilfs-dev/nilfs-utils/releases/download/v" .. version .. "/v" .. version .. ".tar.gz.asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/util-linux",
				},
			},
		},
	},
	runtime = {
		-- Arch Linux lists util-linux, from before its libraries were split
		-- out; the tools link libmount, libblkid and libuuid.
		required = {
			"zoi:@core/glibc",
			"zoi:@core/util-linux:libs",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	cmd(
		[[
		cd "nilfs-utils-$VER"
		autoreconf -fiv
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD (configure defaults to the /usr
	-- prefix and /etc). --enable-usrmerge=bin is what configure detects on
	-- Arch Linux's merged /usr/sbin; it is given so a build host with a
	-- separate /usr/sbin cannot change where the tools go.
	cmd(
		[[
		cd "nilfs-utils-$VER"
		sed -i -e 's#root_sbindir=/sbin#root_sbindir=/usr/bin#' configure
		./configure --sbindir=/usr/bin --with-libmount --enable-usrmerge=bin
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "nilfs-utils-$VER" DESTDIR="$ROOT" sbindir=/usr/bin install LDCONFIG=/bin/true
	]],
		opts
	)

	local src = "nilfs-utils-" .. version
	zdoc(src .. "/README")
	zlicense(src .. "/COPYING")
end

function test()
	-- Mounting needs root and the kernel's NILFS2 driver; formatting and
	-- tuning do not. The staged mkfs.nilfs2 formats an image file with a
	-- label, and nilfs-tune reads its superblock, relabels it and reads
	-- the new label back.
	cmd(
		[=[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		B="$ROOT/usr/bin"
		"$B/mkfs.nilfs2" -V 2>&1 | grep -qF "$VER"
		w="$(mktemp -d "$PWD/nilfs-test.XXXXXX")"
		truncate -s 256M "$w/fs.img"
		"$B/mkfs.nilfs2" -q -K -L zoitest "$w/fs.img"
		"$B/nilfs-tune" -l "$w/fs.img" > "$w/sb"
		grep -q '^Filesystem magic number:[[:space:]]*0x3434' "$w/sb"
		grep -q '^Filesystem volume name:[[:space:]]*zoitest$' "$w/sb"
		"$B/nilfs-tune" -L relabeled "$w/fs.img"
		"$B/nilfs-tune" -l "$w/fs.img" | grep -q '^Filesystem volume name:[[:space:]]*relabeled$'
		rm -rf "$w"
	]=],
		opts
	)
	return true
end
