local version = ZOI.VERSION or "7.2"
-- Upstream publishes the release tarball without a signature. The hash
-- matches Gentoo's Manifest and Alpine Linux's APKBUILD (sha512).
local sha512 = "f99dd1c8f547c3d06e5459ba072438192a49d76c569de7915994beb269645092522d8136a212999382f88ca1d29c50f6482306d47197dc0994d168bcd4141f26"

metadata({
	name = "testdisk",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Checks and undeletes partitions, plus PhotoRec, a signature based file recovery tool",
	website = "https://www.cgsecurity.org/wiki/TestDisk",
	git = "https://github.com/cgsecurity/testdisk",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Christophe Grenier",
		website = "https://www.cgsecurity.org",
	},
	bins = { "fidentify", "photorec", "testdisk" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "testdisk", "photorec" },
		hints = { dnf = "testdisk", pacman = "testdisk" },
	},
	tags = { "c", "cli", "storage", "recovery", "partition" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/e2fsprogs",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/ntfs-3g:libs",
					"zoi:@core/pkgconf",
					"zoi:@core/util-linux",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/e2fsprogs",
			"zoi:@core/glibc",
			"zoi:@core/ncurses",
			"zoi:@core/ntfs-3g:libs",
			"zoi:@core/util-linux:libs",
			"zoi:@core/zlib",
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
			"https://www.cgsecurity.org/testdisk-$VER.tar.bz2" \
			-o "testdisk-$VER.tar.bz2"
		echo "$SHA512  testdisk-$VER.tar.bz2" | sha512sum -c -
		tar -xf "testdisk-$VER.tar.bz2"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD (NTFS through libntfs-3g, ext2/3/4
	-- through libext2fs, no libewf, sudo offered for unprivileged runs),
	-- with the optional libraries named explicitly. Differences: libjpeg
	-- is not in Zoidberg, so PhotoRec recovers JPEG files without checking
	-- them by decoding; the Qt front end (qphotorec) and the reiserfs
	-- library (progsreiserfs) are left out as well.
	cmd(
		[[
		cd "testdisk-$VER"
		./configure \
			--prefix=/usr \
			--with-ext2fs \
			--with-ncurses \
			--with-ntfs3g \
			--with-uuid \
			--with-zlib \
			--without-ewf \
			--without-jpeg \
			--without-ntfs \
			--without-reiserfs \
			--disable-qt \
			--enable-sudo \
			--with-sudo-bin=/usr/bin/sudo
		make
	]],
		opts
	)
end

function package()
	cmd([[make -C "testdisk-$VER" DESTDIR="$ROOT" install]], opts)

	zlicense("testdisk-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		"$ROOT/usr/bin/testdisk" /version | grep -F "Version: $VER"
		"$ROOT/usr/bin/photorec" /version | grep -F "Version: $VER"
		# The libraries it was built with ("none" for those left out).
		libs="$("$ROOT/usr/bin/testdisk" /version | grep -F 'ext2fs lib:')"
		echo "$libs"
		if echo "$libs" | grep -qE 'ext2fs lib: none|ntfs lib: none'; then
			echo "built without libext2fs or libntfs-3g" >&2
			false
		fi
		test -x "$ROOT/usr/bin/fidentify"
	]],
		opts
	)
	return true
end
