local version = ZOI.VERSION or "0.8.9"
-- Upstream publishes the release tarball without a signature. The hash
-- matches Gentoo's Manifest (sha512).
local sha512 = "bd491f3a60a7129ec78a3aa46f78944124a5809671c75b88f2a5d980331729a97af360522ad8fca645ee56956889f4a1cb607635e7d8936da02a708fb7fd4c2f"

metadata({
	name = "fsarchiver",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Safe and flexible file-system backup and deployment tool",
	website = "https://www.fsarchiver.org/",
	git = "https://github.com/fdupoux/fsarchiver",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Francois Dupoux",
		website = "https://www.fsarchiver.org/",
	},
	bins = { "fsarchiver" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "fsarchiver" },
		hints = { dnf = "fsarchiver", pacman = "fsarchiver" },
	},
	tags = { "c", "cli", "backup", "filesystem" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/curl",
					"zoi:@core/e2fsprogs",
					"zoi:@core/gcc",
					"zoi:@core/libgcrypt",
					"zoi:@core/libgpg-error",
					"zoi:@core/lz4",
					"zoi:@core/lzo",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/util-linux",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bzip2",
			"zoi:@core/e2fsprogs",
			"zoi:@core/glibc",
			"zoi:@core/libgcrypt",
			"zoi:@core/libgpg-error",
			"zoi:@core/lz4",
			"zoi:@core/lzo",
			"zoi:@core/util-linux:libs",
			"zoi:@core/xz",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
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
			"https://github.com/fdupoux/fsarchiver/releases/download/$VER/fsarchiver-$VER.tar.gz" \
			-o "fsarchiver-$VER.tar.gz"
		echo "$SHA512  fsarchiver-$VER.tar.gz" | sha512sum -c -
		tar -xf "fsarchiver-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	-- As Arch Linux's PKGBUILD: every compression and the encryption
	-- (libgcrypt) are enabled by default.
	cmd(
		[[
		cd "fsarchiver-$VER"
		./configure --prefix=/usr --sbindir=/usr/bin
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "fsarchiver-$VER" DESTDIR="$ROOT" install
		test ! -e "$ROOT/usr/sbin"
	]],
		opts
	)

	local src = "fsarchiver-" .. version
	zlicense(src .. "/COPYING")
	zdoc(src .. "/README")
	zdoc(src .. "/NEWS")
end

function test()
	-- Saving and restoring file systems needs root and block devices.
	cmd(
		[[
		"$ROOT/usr/bin/fsarchiver" -V 2>&1 | grep -F "$VER"
	]],
		opts
	)
	return true
end
