local version = ZOI.VERSION or "0.3.56"
-- The release tarball attached to the GitHub release (Arch Linux builds
-- the git tag, Alpine Linux GitHub's tag archive: neither is this file).
-- Upstream publishes no signature or checksum, so the hash was computed
-- from a download when this recipe was written.
local sha512 = "b635c6a5026c90d75911cdd552f99efc4cb90511ccbbeeba06944049cca3c1381022fcd5b56c888dfaf4bcbe2c02c0849857d875e3d51eac5aa5c014eb591ed8"

metadata({
	name = "partclone",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Utilities to save and restore the used blocks of a partition",
	website = "https://partclone.org",
	git = "https://github.com/Thomas-Tsai/partclone",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Thomas Tsai, Jazz Yao-Tsung Wang and the partclone contributors",
		website = "https://partclone.org",
	},
	bins = {
		"partclone.btrfs",
		"partclone.chkimg",
		"partclone.dd",
		"partclone.exfat",
		"partclone.extfs",
		"partclone.f2fs",
		"partclone.fat",
		"partclone.hfsp",
		"partclone.imager",
		"partclone.info",
		"partclone.minix",
		"partclone.nilfs2",
		"partclone.ntfs",
		"partclone.reiser4",
		"partclone.reiserfs",
		"partclone.restore",
		"partclone.xfs",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "partclone.extfs" },
		hints = { dnf = "partclone", pacman = "partclone" },
	},
	tags = { "c", "cli", "backup", "filesystem", "imaging" },
	sources = {
		{
			url = "https://github.com/Thomas-Tsai/partclone/releases/download/" .. version .. "/partclone-" .. version .. ".tar.gz",
			sha512 = sha512,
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
					"zoi:@core/docbook-xsl",
					-- reiser4 (static libraries)
					"zoi:@core/libaal",
					"zoi:@core/reiser4progs",
					"zoi:@core/e2fsprogs",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/liburcu",
					"zoi:@core/libtool",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/nilfs-utils",
					"zoi:@core/ntfs-3g:libs",
					"zoi:@core/openssl",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					-- reiserfs
					"zoi:@core/progsreiserfs",
					"zoi:@core/util-linux",
					"zoi:@core/xxhash",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/e2fsprogs",
			"zoi:@core/glibc",
			"zoi:@core/liburcu",
			"zoi:@core/ncurses",
			"zoi:@core/nilfs-utils",
			"zoi:@core/ntfs-3g:libs",
			"zoi:@core/openssl",
			"zoi:@core/progsreiserfs",
			"zoi:@core/util-linux:libs",
			"zoi:@core/xxhash",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	-- Upstream only knows the API of progsreiserfs 0.3.0.
	cmd([[patch -d "partclone-$VER" -Np1 -i "$PKGLUADIR/patches/0001-progsreiserfs-0.3.1.patch"]], opts)
end

function build()
	-- The release tarball ships no configure script, so it is generated
	-- first, as Arch Linux does. Options follow Arch's PKGBUILD: the same
	-- file systems, and also reiserfs (@core/progsreiserfs) and reiser4
	-- (@core/reiser4progs, linked statically with @core/libaal), which
	-- Arch leaves out. Not built: UFS (needs FreeBSD's libufs), VMFS (no
	-- distribution packages libvmfs: vmfs-tools only installs its tools),
	-- JFS (@core/jfsutils installs no library) and ZFS (CDDL); APFS and
	-- the FUSE image mounter are left out, as in Arch. NTFS goes through
	-- libntfs-3g, and configure only warns when it or reiser4's libraries
	-- are missing, so package() checks that their tools were built. The
	-- tests need root and loop devices and are not run.
	cmd(
		[[
		cd "partclone-$VER"
		autoreconf -fi
		./configure \
			--prefix=/usr \
			--sbindir=/usr/bin \
			--with-bashcompdir=/usr/share/bash-completion/completions \
			--enable-extfs \
			--enable-fat \
			--enable-hfsp \
			--enable-btrfs \
			--enable-ncursesw \
			--enable-ntfs \
			--enable-exfat \
			--enable-f2fs \
			--enable-minix \
			--enable-nilfs2 \
			--enable-reiserfs \
			--enable-reiser4 \
			--enable-xfs
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "partclone-$VER"
		make PREFIX=/usr DESTDIR="$ROOT" install
		test -x "$ROOT/usr/bin/partclone.ntfs"
		test -x "$ROOT/usr/bin/partclone.reiser4"
		test -x "$ROOT/usr/bin/partclone.reiserfs"
		test -f "$ROOT/usr/share/man/man8/partclone.8"
		# As Arch Linux: every command loads its completion from the
		# partclone one.
		comp="$ROOT/usr/share/bash-completion/completions"
		for binfile in "$ROOT/usr/bin/"*; do
			ln -s partclone "$comp/${binfile##*/}"
		done
	]],
		opts
	)

	zlicense("partclone-" .. version .. "/COPYING")
end

function test()
	-- Cloning needs a block device or a file-system image made with the
	-- matching mkfs; the version of each tool does not.
	cmd(
		[[
		for tool in dd extfs xfs btrfs fat exfat ntfs f2fs nilfs2 hfsp minix reiserfs reiser4 restore info chkimg; do
			"$ROOT/usr/bin/partclone.$tool" -v 2>&1 | grep -F "$VER"
		done
		test -L "$ROOT/usr/bin/partclone.ext4"
	]],
		opts
	)
	return true
end
