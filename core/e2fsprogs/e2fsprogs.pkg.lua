local version = ZOI.VERSION or "1.47.4"
local sha512 =
	"c316ce38d73786fb45b3728cd31991fe81b14a1e61dae645f3471c3f35983c4394e4606b47194c3e607897b7ae5a5ef1d376adb204383afa8c4219db8617d970"
-- Release signing key (Theodore Ts'o), matches Arch's validpgpkeys.
local signing_key = "3AB057B7E78D945C8C5591FBD36F769BC11804F0"

metadata({
	name = "e2fsprogs",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Ext2/3/4 filesystem utilities",
	website = "https://e2fsprogs.sourceforge.net",
	license = "GPL-2.0-only AND LGPL-2.0-only AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Theodore Ts'o",
		website = "https://e2fsprogs.sourceforge.net",
	},
	bins = {
		"badblocks",
		"chattr",
		"compile_et",
		"debugfs",
		"dumpe2fs",
		"e2freefrag",
		"e2fsck",
		"e2image",
		"e2label",
		"e2mmpstatus",
		"e2scrub",
		"e2scrub_all",
		"e2undo",
		"e4crypt",
		"e4defrag",
		"filefrag",
		"fsck.ext2",
		"fsck.ext3",
		"fsck.ext4",
		"logsave",
		"lsattr",
		"mk_cmds",
		"mke2fs",
		"mkfs.ext2",
		"mkfs.ext3",
		"mkfs.ext4",
		"mklost+found",
		"resize2fs",
		"tune2fs",
	},
	-- Binaries of sub-packages other than the ones above.
	sub_bins = {
		fuse2fs = { "fuse2fs" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libcom_err.so.2", "libe2p.so.2", "libext2fs.so.2", "libss.so.2" },
			hints = { dnf = "libcom_err e2fsprogs-libs libss", pacman = "e2fsprogs" },
		},
		fuse2fs = {
			commands = { "fuse2fs" },
			hints = { dnf = "e2fsprogs" },
		},
	},
	-- fuse2fs: the ext2/3/4 FUSE driver, Arch's fuse2fs.
	sub_packages = { "main", "fuse2fs" },
	main_subs = { "main" },
	backup = {
		"${usrroot}/etc/mke2fs.conf",
		"${usrroot}/etc/e2scrub.conf",
	},
	tags = { "c", "cli", "filesystem", "ext4" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/fuse3",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@core/tar",
					"zoi:@core/util-linux",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/glibc",
					"zoi:@core/util-linux:libs",
				},
			},
			fuse2fs = {
				required = {
					"zoi:@core/e2fsprogs",
					"zoi:@core/fuse3",
					"zoi:@core/glibc",
				},
			},
		},
	},
})

local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	-- prepare() runs again for every sub-package in the same build
	-- directory; download, verify and unpack only once.
	if UTILS.FS.exists(BUILD_DIR .. "/e2fsprogs-" .. version .. "/.zoi-prepared") then
		return
	end
	local tarball = "e2fsprogs-" .. version .. ".tar.xz"
	cmd(
		[[
		fetch() {
			for base in \
				"https://cdn.kernel.org/pub/linux/kernel/people/tytso/e2fsprogs/v$VER" \
				"https://www.kernel.org/pub/linux/kernel/people/tytso/e2fsprogs/v$VER" \
				"https://mirrors.kernel.org/pub/linux/kernel/people/tytso/e2fsprogs/v$VER"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "e2fsprogs-$VER.tar.xz"
		fetch "e2fsprogs-$VER.tar.sign"
		echo "$SHA512  e2fsprogs-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	cmd([[xz -dkf "e2fsprogs-$VER.tar.xz"]], opts)
	local tar = tarball:gsub("%.xz$", "")
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tar, tar .. ".sign", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd(
		[[
		tar -xf "e2fsprogs-$VER.tar.xz"
		cd "e2fsprogs-$VER"
		# Remove the unnecessary init.d directory
		sed -i '/init\.d/s|^|#|' misc/Makefile.in
		touch .zoi-prepared
	]],
		opts
	)
end

function build()
	-- build() runs again for every sub-package in the same build directory;
	-- the first run builds everything, the later ones have nothing to do.
	if UTILS.FS.exists(BUILD_DIR .. "/.zoi-built") then
		return
	end
	-- libuuid/libblkid come from util-linux. fuse2fs (against fuse3) is
	-- built as in Arch and split into the fuse2fs sub-package.
	cmd(
		[[
		cd "e2fsprogs-$VER"
		./configure \
			--prefix=/usr \
			--with-root-prefix="" \
			--libdir=/usr/lib \
			--libexecdir=/usr/lib \
			--sbindir=/usr/bin \
			--enable-elf-shlibs \
			--disable-fsck \
			--disable-uuidd \
			--disable-libuuid \
			--disable-libblkid
		make -j"$(nproc)"
		# Fail here, not in package(), if configure did not find fuse3.
		test -x misc/fuse2fs
		touch "$BUILD_DIR/.zoi-built"
	]],
		opts
	)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "main" or sub == "" then
		cmd(
			[[
			cd "e2fsprogs-$VER"
			make -j1 DESTDIR="$ROOT" install install-libs

			sed -i -e 's/^AWK=.*/AWK=awk/' "$ROOT/usr/bin/compile_et"

			# Remove references to the build directory
			sed -i -e 's#^DIR=.*#DIR="/usr/share/ss"#' "$ROOT/usr/bin/mk_cmds"
			sed -i -e 's#^DIR=.*#DIR="/usr/share/et"#' "$ROOT/usr/bin/compile_et"

			# Remove static libraries with a shared counterpart
			rm "$ROOT"/usr/lib/lib{com_err,e2p,ext2fs,ss}.a

			# fuse2fs is the fuse2fs sub-package
			rm "$ROOT"/usr/{bin/fuse2fs,share/man/man1/fuse2fs.1}
		]],
			opts
		)
	elseif sub == "fuse2fs" then
		cmd(
			[[
			cd "e2fsprogs-$VER"
			install -D -m0755 misc/fuse2fs "$ROOT/usr/bin/fuse2fs"
			install -D -m0644 misc/fuse2fs.1 "$ROOT/usr/share/man/man1/fuse2fs.1"
		]],
			opts
		)
	end
	zlicense("e2fsprogs-" .. version .. "/NOTICE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "fuse2fs" then
		cmd([[test -x "$ROOT/usr/bin/fuse2fs" && test -f "$ROOT/usr/share/man/man1/fuse2fs.1"]], opts)
	else
		-- Make a small ext4 image and check it.
		cmd(
			[[
			test -e "$ROOT/usr/lib/libext2fs.so.2"
			test -f "$ROOT/usr/include/ext2fs/ext2fs.h"
			test -f "$ROOT/usr/lib/pkgconfig/ext2fs.pc"
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			export MKE2FS_CONFIG="$ROOT/etc/mke2fs.conf"
			rm -f e2fs-test.img
			truncate -s 8M e2fs-test.img
			"$ROOT/usr/bin/mke2fs" -q -F -t ext4 e2fs-test.img
			"$ROOT/usr/bin/e2fsck" -fn e2fs-test.img
			"$ROOT/usr/bin/dumpe2fs" -h e2fs-test.img | grep -q '^Filesystem features:.*extent'
			rm e2fs-test.img
		]],
			opts
		)
	end
	return true
end
