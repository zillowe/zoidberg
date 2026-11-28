local version = ZOI.VERSION or "2.3.1"
-- No distribution publishes a sha512 for this release; it was computed from
-- the release tarball, whose sha256 matches Arch Linux's PKGBUILD and whose
-- signature verified against the key below.
local sha512 =
	"db4cc9873be95ac40a8ca2671f0f765ac38fbfc6ef98562a2828234c8c33a813239b2015354df46efc61929af4ede404419439fc56668d1ed8ad53eca572947d"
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
	backup = {
		"${usrroot}/etc/nilfs_cleanerd.conf",
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"pacman:autoconf",
					"pacman:automake",
					"pacman:base-devel",
					"pacman:curl",
					"pacman:gcc",
					"pacman:libtool",
					"pacman:make",
					"pacman:util-linux",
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
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "nilfs-utils-" .. version .. ".tar.bz2"
	cmd(
		[[
		base="https://nilfs.sourceforge.io/download"
		curl -sSfL --retry 3 --retry-all-errors "$base/nilfs-utils-$VER.tar.bz2" -o "nilfs-utils-$VER.tar.bz2"
		curl -sSfL --retry 3 --retry-all-errors "$base/nilfs-utils-$VER.tar.bz2.asc" -o "nilfs-utils-$VER.tar.bz2.asc"
		echo "$SHA512  nilfs-utils-$VER.tar.bz2" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd(
		[[
		tar -xf "nilfs-utils-$VER.tar.bz2"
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
	cmd([[LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/mkfs.nilfs2" -V]], opts)
	return true
end
