local version = ZOI.VERSION or "1.17.0"
-- Upstream publishes no release tarball (only signed git tags, by Jaegeuk
-- Kim D3452A79D8C2B4EAC656F4224014A87E824850D2 as in Arch Linux's
-- validpgpkeys), so this is kernel.org's cgit archive of the tag. The hash
-- matches the one Gentoo records for the same archive (sys-fs/f2fs-tools
-- Manifest).
local sha512 = "9f1fd3c8f98fa947ce250a8284335126d6a5d96521084caa700344ea2a3b9a398be98a653da92ddec65fc282b34a6ceb03074c3def677e022643f637fbaf5e9a"

metadata({
	name = "f2fs-tools",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tools for Flash-Friendly File System (F2FS)",
	website = "https://git.kernel.org/pub/scm/linux/kernel/git/jaegeuk/f2fs-tools.git/about/",
	git = "https://git.kernel.org/pub/scm/linux/kernel/git/jaegeuk/f2fs-tools.git",
	-- As Arch Linux: the tools are GPL-2.0, lib/ and include/ dual-licensed.
	license = "GPL-2.0-only AND (GPL-2.0-only OR LGPL-2.1-only)",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jaegeuk Kim and the f2fs-tools contributors",
		website = "https://git.kernel.org/pub/scm/linux/kernel/git/jaegeuk/f2fs-tools.git",
	},
	bins = {
		"defrag.f2fs",
		"dump.f2fs",
		"f2fs_io",
		"f2fscrypt",
		"f2fslabel",
		"fibmap.f2fs",
		"fsck.f2fs",
		"inject.f2fs",
		"mkfs.f2fs",
		"parse.f2fs",
		"resize.f2fs",
		"sload.f2fs",
	},
	provides = { "libf2fs.so", "libf2fs_format.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "mkfs.f2fs" },
		hints = { dnf = "f2fs-tools", pacman = "f2fs-tools" },
	},
	tags = { "c", "cli", "filesystem", "f2fs" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/lz4",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/util-linux:libs",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/lz4",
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
			"https://git.kernel.org/pub/scm/linux/kernel/git/jaegeuk/f2fs-tools.git/snapshot/f2fs-tools-$VER.tar.gz" \
			-o "f2fs-tools-$VER.tar.gz"
		echo "$SHA512  f2fs-tools-$VER.tar.gz" | sha512sum -c -
		tar -xf "f2fs-tools-$VER.tar.gz"
		# The tag archive has no generated build system (as Arch Linux).
		cd "f2fs-tools-$VER"
		autoreconf -fi
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD. lz4 (compression) and libuuid
	-- and libblkid are found by configure; SELinux and LZO are not used.
	cmd(
		[[
		cd "f2fs-tools-$VER"
		./configure \
			--prefix=/usr \
			--sbindir=/usr/bin \
			--disable-static \
			--with-lz4 \
			--without-lzo2 \
			--without-selinux
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "f2fs-tools-$VER" DESTDIR="$ROOT" sbindir=/usr/bin install
		# Libtool archives are not shipped (as with Arch's !libtool).
		find "$ROOT/usr/lib" -name '*.la' -delete
	]],
		opts
	)

	zlicense("f2fs-tools-" .. version .. "/COPYING")
end

function test()
	-- Upstream has no test suite that runs without a kernel and root; this
	-- formats and checks an image file.
	cmd(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		truncate -s 256M f2fs-test.img
		"$ROOT/usr/bin/mkfs.f2fs" -f -l ZOITEST f2fs-test.img
		"$ROOT/usr/bin/fsck.f2fs" f2fs-test.img
		"$ROOT/usr/bin/dump.f2fs" f2fs-test.img >/dev/null
		rm -f f2fs-test.img
	]],
		opts
	)
	return true
end
